import 'package:sqflite/sqflite.dart';

import '../constants.dart';
import 'models.dart';
import 'password.dart';

/// Хэрэглэгчид шууд харуулах алдаа.
class AppError implements Exception {
  const AppError(this.message);
  final String message;

  @override
  String toString() => message;
}

enum ProductSort {
  newest('Шинэ нь эхэндээ'),
  priceDesc('Үнэ: Ихээс бага'),
  priceAsc('Үнэ: Багаас их');

  const ProductSort(this.label);
  final String label;
}

enum OrderScope { buyer, seller, all }

/// Өгөгдлийн сантай харилцах цорын ганц давхарга. Дараа нь сервертэй
/// холбохдоо зөвхөн энэ классыг солино.
class Repository {
  Repository(this._db);
  final Database _db;

  void _requireAdmin(User user) {
    if (!user.isAdmin) throw const AppError('Зөвхөн админ хийх эрхтэй.');
  }

  // --------------------------------------------------------------- Бүртгэл

  Future<User?> userById(int id) async {
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : User.fromRow(rows.first);
  }

  Future<User?> currentUser() async {
    final rows = await _db.query('session');
    return rows.isEmpty ? null : userById(rows.first['user_id'] as int);
  }

  Future<User> register(String name, String email, String password) async {
    final hash = await hashPassword(password);
    final int id;
    try {
      id = await _db.insert('users', {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password_hash': hash,
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const AppError('Энэ и-мэйл бүртгэлтэй байна.');
      }
      rethrow;
    }
    return _startSession(id);
  }

  Future<User> login(String email, String password) async {
    final rows = await _db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
    );
    if (rows.isEmpty ||
        !await verifyPassword(
          password,
          rows.first['password_hash'] as String,
        )) {
      throw const AppError('И-мэйл эсвэл нууц үг буруу байна.');
    }
    return _startSession(rows.first['id'] as int);
  }

  Future<User> _startSession(int userId) async {
    await _db.insert('session', {
      'id': 1,
      'user_id': userId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return (await userById(userId))!;
  }

  Future<void> logout() => _db.delete('session');

  Future<void> changePassword(User user, String current, String next) async {
    final rows = await _db.query(
      'users',
      columns: ['password_hash'],
      where: 'id = ?',
      whereArgs: [user.id],
    );
    if (!await verifyPassword(current, rows.first['password_hash'] as String)) {
      throw const AppError('Одоогийн нууц үг буруу байна.');
    }
    await _updateUser(user.id, {'password_hash': await hashPassword(next)});
  }

  Future<void> setNotifyDelivery(User user, bool on) =>
      _updateUser(user.id, {'notify_delivery': on ? 1 : 0});

  Future<void> setNotifyNew(User user, bool on) =>
      _updateUser(user.id, {'notify_new': on ? 1 : 0});

  Future<void> setPayMethod(User user, String method) =>
      _updateUser(user.id, {'pay_method': method});

  Future<void> _updateUser(int id, DbRow values) =>
      _db.update('users', values, where: 'id = ?', whereArgs: [id]);

  // ----------------------------------------------------- Худалдагчийн эрх

  Future<void> requestSeller(User user, String location, String phone) async {
    if (user.isSeller) return;
    await _updateUser(user.id, {
      'seller_status': SellerStatus.pending.name,
      'seller_location': location,
      'seller_phone': phone.trim(),
    });
  }

  Future<List<User>> sellerRequests(User admin) async {
    _requireAdmin(admin);
    final rows = await _db.query(
      'users',
      where: 'seller_status = ?',
      whereArgs: [SellerStatus.pending.name],
    );
    return rows.map(User.fromRow).toList();
  }

  Future<void> decideSeller(
    User admin,
    int userId, {
    required bool approve,
  }) async {
    _requireAdmin(admin);
    final status = approve ? SellerStatus.approved : SellerStatus.rejected;
    await _updateUser(userId, {'seller_status': status.name});
  }

  // ------------------------------------------------------------------ Зар

  static const _productSql = '''
    SELECT p.*, u.name AS seller_name,
      (SELECT AVG(rating) FROM reviews WHERE product_id = p.id) AS rating,
      (SELECT COUNT(*) FROM reviews WHERE product_id = p.id) AS review_count
    FROM products p JOIN users u ON u.id = p.seller_id
    WHERE p.deleted = 0''';

  Future<List<Product>> products({
    String search = '',
    String? type,
    ProductSort sort = ProductSort.newest,
    int? sellerId,
  }) async {
    final order = switch (sort) {
      ProductSort.newest => 'p.id DESC',
      ProductSort.priceDesc => 'p.price DESC, p.id DESC',
      ProductSort.priceAsc => 'p.price ASC, p.id DESC',
    };
    final rows = await _db.rawQuery(
      '$_productSql'
      '${type == null ? '' : ' AND p.type = ?'}'
      '${sellerId == null ? '' : ' AND p.seller_id = ?'}'
      ' ORDER BY $order',
      [?type, ?sellerId],
    );
    // SQLite кирилл үсгийн том/жижгийг ялгадаг тул нэрээр хайхыг энд хийнэ.
    final needle = search.trim().toLowerCase();
    return rows
        .map(Product.fromRow)
        .where((p) => p.name.toLowerCase().contains(needle))
        .toList();
  }

  Future<Product?> product(int id) async {
    final rows = await _db.rawQuery('$_productSql AND p.id = ?', [id]);
    return rows.isEmpty ? null : Product.fromRow(rows.first);
  }

  /// [id] null бол шинэ зар нэмнэ, үгүй бол өөрийн зарыг засна.
  Future<void> saveProduct(User seller, int? id, DbRow values) async {
    if (!seller.isSeller) {
      throw const AppError('Зөвхөн баталгаажсан худалдагч зар тавина.');
    }
    if (id == null) {
      await _db.insert('products', {...values, 'seller_id': seller.id});
    } else {
      await _db.update(
        'products',
        values,
        where: 'id = ? AND seller_id = ?',
        whereArgs: [id, seller.id],
      );
    }
  }

  /// Өмнөх захиалга эвдрэхээс сэргийлж зарыг нууж устгана.
  Future<void> deleteProduct(User actor, int id) => _db.update(
    'products',
    {'deleted': 1},
    where: actor.isAdmin ? 'id = ?' : 'id = ? AND seller_id = ?',
    whereArgs: [id, if (!actor.isAdmin) actor.id],
  );

  // ----------------------------------------------------------------- Сагс

  Future<List<CartLine>> cart(int userId) async {
    final rows = await _db.query(
      'cart_items',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    final lines = <CartLine>[];
    for (final row in rows) {
      final item = await product(row['product_id'] as int);
      if (item != null) {
        lines.add(CartLine(item, (row['kg'] as num).toDouble()));
      }
    }
    return lines;
  }

  Future<void> addToCart(User user, Product product, double kg) async {
    final rows = await _db.query(
      'cart_items',
      where: 'user_id = ? AND product_id = ?',
      whereArgs: [user.id, product.id],
    );
    final existing = rows.isEmpty ? 0.0 : (rows.first['kg'] as num).toDouble();
    await setCartKg(user, product, existing + kg);
  }

  Future<void> setCartKg(User user, Product product, double kg) async {
    if (product.sellerId == user.id) {
      throw const AppError('Өөрийн зарыг худалдан авах боломжгүй.');
    }
    if (kg > product.stock) {
      throw AppError('Үлдэгдэл хүрэлцэхгүй: ${formatKg(product.stock)}.');
    }
    await _db.insert('cart_items', {
      'user_id': user.id,
      'product_id': product.id,
      'kg': kg,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeFromCart(User user, int productId) => _db.delete(
    'cart_items',
    where: 'user_id = ? AND product_id = ?',
    whereArgs: [user.id, productId],
  );

  // ----------------------------------------------------------------- Хаяг

  Future<List<Address>> addresses(int userId) async {
    final rows = await _db.query(
      'addresses',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'is_default DESC, id DESC',
    );
    return rows.map(Address.fromRow).toList();
  }

  Future<void> saveAddress(User user, int? id, DbRow values) async {
    if (id == null) {
      final isFirst = (await addresses(user.id)).isEmpty;
      await _db.insert('addresses', {
        ...values,
        'user_id': user.id,
        'is_default': isFirst ? 1 : 0,
      });
    } else {
      await _db.update(
        'addresses',
        values,
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, user.id],
      );
    }
  }

  Future<void> setDefaultAddress(User user, int id) => _db.rawUpdate(
    'UPDATE addresses SET is_default = (id = ?) WHERE user_id = ?',
    [id, user.id],
  );

  Future<void> deleteAddress(User user, Address address) async {
    await _db.delete(
      'addresses',
      where: 'id = ? AND user_id = ?',
      whereArgs: [address.id, user.id],
    );
    if (address.isDefault) {
      final rest = await addresses(user.id);
      if (rest.isNotEmpty) await setDefaultAddress(user, rest.first.id);
    }
  }

  // ------------------------------------------------------------- Захиалга

  /// Худалдагч тус бүрд нэг захиалга үүсгэж, үлдэгдлээс хасна.
  /// Аль нэг мах хүрэлцэхгүй бол юу ч өөрчлөгдөхгүй.
  Future<void> placeOrder(
    User buyer,
    List<CartLine> lines,
    Address address,
    String payMethod, {
    required bool clearCart,
  }) => _db.transaction((txn) async {
    final bySeller = <int, List<CartLine>>{};
    for (final line in lines) {
      if (line.product.sellerId == buyer.id) {
        throw const AppError('Өөрийн зарыг худалдан авах боломжгүй.');
      }
      bySeller.putIfAbsent(line.product.sellerId, () => []).add(line);
    }
    for (final MapEntry(key: sellerId, value: group) in bySeller.entries) {
      final orderId = await txn.insert('orders', {
        'buyer_id': buyer.id,
        'seller_id': sellerId,
        'address': address.text,
        'pay_method': payMethod,
        'subtotal': group.fold<int>(0, (sum, l) => sum + l.total),
        'delivery_fee': deliveryFee,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      for (final line in group) {
        final product = line.product;
        final updated = await txn.rawUpdate(
          'UPDATE products SET stock = stock - ? '
          'WHERE id = ? AND deleted = 0 AND price = ? AND stock >= ?',
          [line.kg, product.id, product.price, line.kg],
        );
        if (updated == 0) {
          throw AppError(
            '"${product.name}" хүрэлцэхгүй эсвэл зар нь өөрчлөгдсөн байна.',
          );
        }
        await txn.insert('order_items', {
          'order_id': orderId,
          'product_id': product.id,
          'name': product.name,
          'price': product.price,
          'kg': line.kg,
        });
      }
    }
    if (clearCart) {
      await txn.delete(
        'cart_items',
        where: 'user_id = ?',
        whereArgs: [buyer.id],
      );
    }
  });

  static const _orderSql = '''
    SELECT o.*, b.name AS buyer_name, s.name AS seller_name
    FROM orders o
    JOIN users b ON b.id = o.buyer_id
    JOIN users s ON s.id = o.seller_id''';

  Future<List<Order>> orders(User user, OrderScope scope) async {
    if (scope == OrderScope.all) _requireAdmin(user);
    final where = switch (scope) {
      OrderScope.buyer => ' WHERE o.buyer_id = ?',
      OrderScope.seller => ' WHERE o.seller_id = ?',
      OrderScope.all => '',
    };
    final rows = await _db.rawQuery('$_orderSql$where ORDER BY o.id DESC', [
      if (scope != OrderScope.all) user.id,
    ]);
    return [for (final row in rows) await _withItems(row)];
  }

  Future<Order?> order(User user, int id) async {
    final rows = await _db.rawQuery('$_orderSql WHERE o.id = ?', [id]);
    if (rows.isEmpty) return null;
    final order = await _withItems(rows.first);
    final allowed =
        user.isAdmin || order.buyerId == user.id || order.sellerId == user.id;
    return allowed ? order : null;
  }

  Future<Order> _withItems(DbRow row) async {
    final items = await _db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [row['id']],
    );
    return Order.fromRow(row, items.map(OrderItem.fromRow).toList());
  }

  /// Зөвшөөрөгдөх шилжилт: хүлээгдэж буй → батлагдсан/цуцлагдсан,
  /// батлагдсан → хүргэгдсэн/цуцлагдсан. Цуцлахад үлдэгдэл буцаж нэмэгдэнэ.
  Future<void> setOrderStatus(User seller, Order order, OrderStatus next) =>
      _db.transaction((txn) async {
        final from = switch (next) {
          OrderStatus.approved => [OrderStatus.pending],
          OrderStatus.delivered => [OrderStatus.approved],
          OrderStatus.cancelled => [OrderStatus.pending, OrderStatus.approved],
          OrderStatus.pending => throw const AppError('Буруу төлөв.'),
        };
        final updated = await txn.update(
          'orders',
          {'status': next.name},
          where:
              'id = ? AND seller_id = ? AND '
              'status IN (${List.filled(from.length, '?').join(',')})',
          whereArgs: [order.id, seller.id, ...from.map((s) => s.name)],
        );
        if (updated == 0) {
          throw const AppError('Захиалгын төлөвийг өөрчлөх боломжгүй.');
        }
        if (next == OrderStatus.cancelled) {
          for (final item in order.items) {
            await txn.rawUpdate(
              'UPDATE products SET stock = stock + ? WHERE id = ?',
              [item.kg, item.productId],
            );
          }
        }
      });

  // -------------------------------------------------------------- Үнэлгээ

  Future<List<Review>> reviews({int? productId, int? userId}) async {
    final rows = await _db.rawQuery(
      '''
      SELECT r.*, p.name AS product_name, u.name AS user_name
      FROM reviews r
      JOIN products p ON p.id = r.product_id
      JOIN users u ON u.id = r.user_id
      WHERE 1 = 1
      ${productId == null ? '' : 'AND r.product_id = ?'}
      ${userId == null ? '' : 'AND r.user_id = ?'}
      ORDER BY r.created_at DESC, r.id DESC''',
      [?productId, ?userId],
    );
    return rows.map(Review.fromRow).toList();
  }

  /// Зөвхөн хүргэгдсэн захиалгатай махыг үнэлнэ.
  Future<bool> canReview(User user, int productId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT 1 FROM orders o JOIN order_items i ON i.order_id = o.id
      WHERE o.buyer_id = ? AND i.product_id = ? AND o.status = 'delivered'
      LIMIT 1''',
      [user.id, productId],
    );
    return rows.isNotEmpty;
  }

  Future<void> saveReview(
    User user,
    int productId,
    int rating,
    String comment,
  ) async {
    if (!await canReview(user, productId)) {
      throw const AppError('Зөвхөн худалдан авсан махаа үнэлэх боломжтой.');
    }
    await _db.insert('reviews', {
      'product_id': productId,
      'user_id': user.id,
      'rating': rating,
      'comment': comment.trim(),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteReview(User actor, int id) => _db.delete(
    'reviews',
    where: actor.isAdmin ? 'id = ?' : 'id = ? AND user_id = ?',
    whereArgs: [id, if (!actor.isAdmin) actor.id],
  );
}
