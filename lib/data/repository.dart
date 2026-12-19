import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_auth/firebase_auth.dart' as auth;

import '../constants.dart';
import 'models.dart';

/// Хэрэглэгчид шууд харуулах алдаа.
class AppError implements Exception {
  const AppError(this.message);
  final String message;

  /// Firebase-ийн алдааг монгол мессеж болгоно.
  factory AppError.firebase(FirebaseException e) => AppError(switch (e.code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'И-мэйл эсвэл нууц үг буруу байна.',
    'email-already-in-use' => 'Энэ и-мэйл бүртгэлтэй байна.',
    'invalid-email' => 'И-мэйл хаяг буруу байна.',
    'weak-password' => 'Нууц үг хэт сул байна.',
    'user-disabled' => 'Энэ бүртгэлийг хаасан байна.',
    'too-many-requests' =>
      'Хэт олон оролдлоо. Түр хүлээгээд дахин оролдоно уу.',
    'network-request-failed' ||
    'unavailable' => 'Интернэт холболтоо шалгана уу.',
    'operation-not-allowed' || 'configuration-not-found' =>
      'Firebase дээр и-мэйлээр нэвтрэх боломжийг асаагаагүй байна.',
    'permission-denied' => 'Танд энэ үйлдлийг хийх эрх алга.',
    _ => 'Алдаа гарлаа (${e.code}). Дахин оролдоно уу.',
  });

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

/// Firebase-тэй харилцах цорын ганц давхарга. Эрхийн жинхэнэ шалгалт
/// `firestore.rules`-д байгаа; эндхийнх нь ойлгомжтой мессеж өгөхөд зориулсан.
class Repository {
  Repository(this._db, this._auth);
  final FirebaseFirestore _db;
  final auth.FirebaseAuth _auth;

  /// Нэг захиалгын тооцоонд багтах махны төрлийн дээд тоо (firestore.rules).
  static const maxOrderLines = 8;

  CollectionReference<Json> get _users => _db.collection('users');
  CollectionReference<Json> get _products => _db.collection('products');
  CollectionReference<Json> get _orders => _db.collection('orders');
  CollectionReference<Json> get _reviews => _db.collection('reviews');
  CollectionReference<Json> _cart(String userId) =>
      _users.doc(userId).collection('cart');
  CollectionReference<Json> _addresses(String userId) =>
      _users.doc(userId).collection('addresses');

  // --------------------------------------------------------------- Бүртгэл

  Future<User?> userById(String id) async {
    final doc = await _users.doc(id).get();
    return doc.exists ? User.fromJson(doc.id, doc.data()!) : null;
  }

  Future<User?> currentUser() async {
    final account = await _auth.authStateChanges().first;
    return account == null ? null : _profile(account);
  }

  Future<User> register(String name, String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _profile(credential.user!, name: name.trim());
  }

  Future<User> login(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _profile(credential.user!);
  }

  /// Профайлыг уншина. Бүртгүүлэх үед сүлжээ тасарч үүсээгүй үлдсэн бол
  /// дараагийн нэвтрэлтээр үүсгэнэ.
  Future<User> _profile(auth.User account, {String? name}) async {
    final existing = await userById(account.uid);
    if (existing != null) return existing;
    final email = account.email!;
    await _users.doc(account.uid).set({
      'name': name ?? email.split('@').first,
      'email': email,
      'isAdmin': false,
      'sellerStatus': SellerStatus.none.name,
      'payMethod': payMethods.first,
      'notifyDelivery': true,
      'notifyNew': false,
    });
    return (await userById(account.uid))!;
  }

  Future<void> logout() => _auth.signOut();

  Future<void> changePassword(User user, String current, String next) async {
    final account = _auth.currentUser!;
    try {
      await account.reauthenticateWithCredential(
        auth.EmailAuthProvider.credential(email: user.email, password: current),
      );
    } on FirebaseException catch (e) {
      if (e.code == 'invalid-credential' || e.code == 'wrong-password') {
        throw const AppError('Одоогийн нууц үг буруу байна.');
      }
      rethrow;
    }
    await account.updatePassword(next);
  }

  Future<void> setNotifyDelivery(User user, bool on) =>
      _users.doc(user.id).update({'notifyDelivery': on});

  Future<void> setNotifyNew(User user, bool on) =>
      _users.doc(user.id).update({'notifyNew': on});

  Future<void> setPayMethod(User user, String method) =>
      _users.doc(user.id).update({'payMethod': method});

  /// Өөр төхөөрөмж дээр хийсэн, тухайн хэрэглэгчид хамаатай өөрчлөлтүүд.
  List<Stream<Object?>> changes(User user) => user.isAdmin
      ? [_pendingSellers.snapshots(), _orders.snapshots()]
      : [
          _users.doc(user.id).snapshots(),
          for (final scope in [OrderScope.buyer, OrderScope.seller])
            _ordersOf(user, scope).snapshots(),
        ];

  // ----------------------------------------------------- Худалдагчийн эрх

  Query<Json> get _pendingSellers =>
      _users.where('sellerStatus', isEqualTo: SellerStatus.pending.name);

  Future<void> requestSeller(User user, String location, String phone) =>
      _users.doc(user.id).update({
        'sellerStatus': SellerStatus.pending.name,
        'sellerLocation': location,
        'sellerPhone': phone.trim(),
      });

  Future<List<User>> sellerRequests() async {
    final result = await _pendingSellers.get();
    return [for (final d in result.docs) User.fromJson(d.id, d.data())];
  }

  Future<void> decideSeller(String userId, {required bool approve}) {
    final status = approve ? SellerStatus.approved : SellerStatus.rejected;
    return _users.doc(userId).update({'sellerStatus': status.name});
  }

  // ------------------------------------------------------------------ Зар

  Future<List<Product>> products({
    String search = '',
    String? type,
    ProductSort sort = ProductSort.newest,
    String? sellerId,
  }) async {
    Query<Json> query = _products.where('deleted', isEqualTo: false);
    if (type != null) query = query.where('type', isEqualTo: type);
    if (sellerId != null) query = query.where('sellerId', isEqualTo: sellerId);
    final result = await query.get();
    // Firestore текстийн хэсгээр хайдаггүй тул хайлт, эрэмбийг энд хийнэ.
    final needle = search.trim().toLowerCase();
    int newest(Product a, Product b) => b.createdAt.compareTo(a.createdAt);
    return [for (final d in result.docs) Product.fromJson(d.id, d.data())]
        .where((p) => p.name.toLowerCase().contains(needle))
        .toList()
      ..sort((a, b) {
        final byPrice = switch (sort) {
          ProductSort.newest => 0,
          ProductSort.priceDesc => b.price.compareTo(a.price),
          ProductSort.priceAsc => a.price.compareTo(b.price),
        };
        return byPrice != 0 ? byPrice : newest(a, b);
      });
  }

  Future<Product?> product(String id) async =>
      _activeProduct(await _products.doc(id).get());

  Product? _activeProduct(DocumentSnapshot<Json> doc) {
    if (!doc.exists) return null;
    final product = Product.fromJson(doc.id, doc.data()!);
    return product.deleted ? null : product;
  }

  /// [id] null бол шинэ зар нэмнэ, үгүй бол өөрийн зарыг засна.
  Future<void> saveProduct(
    User seller,
    String? id, {
    required Json values,
    required Uint8List? image,
  }) async {
    if (!seller.isSeller) {
      throw const AppError('Зөвхөн баталгаажсан худалдагч зар тавина.');
    }
    final data = {...values, 'image': image == null ? null : Blob(image)};
    if (id != null) return _products.doc(id).update(data);
    await _products.add({
      ...data,
      'sellerId': seller.id,
      'sellerName': seller.name,
      'ratingSum': 0,
      'ratingCount': 0,
      'lastOrderId': null,
      'deleted': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Өмнөх захиалга эвдрэхээс сэргийлж зарыг нууж устгана.
  Future<void> deleteProduct(String id) =>
      _products.doc(id).update({'deleted': true});

  // ----------------------------------------------------------------- Сагс

  Future<List<CartLine>> cart(String userId) async {
    final items = await _cart(userId).get();
    final lines = await Future.wait(
      items.docs.map((item) async {
        final found = await product(item.id);
        return found == null
            ? null
            : CartLine(found, (item.data()['kg'] as num).toDouble());
      }),
    );
    return lines.nonNulls.toList();
  }

  Future<void> addToCart(User user, Product product, double kg) async {
    final item = await _cart(user.id).doc(product.id).get();
    final existing = (item.data()?['kg'] as num?)?.toDouble() ?? 0;
    await setCartKg(user, product, existing + kg);
  }

  Future<void> setCartKg(User user, Product product, double kg) async {
    if (product.sellerId == user.id) {
      throw const AppError('Өөрийн зарыг худалдан авах боломжгүй.');
    }
    if (kg > product.stock) {
      throw AppError('Үлдэгдэл хүрэлцэхгүй: ${formatKg(product.stock)}.');
    }
    await _cart(user.id).doc(product.id).set({'kg': kg});
  }

  Future<void> removeFromCart(User user, String productId) =>
      _cart(user.id).doc(productId).delete();

  // ----------------------------------------------------------------- Хаяг

  Future<List<Address>> addresses(String userId) async {
    final result = await _addresses(userId).get();
    final all = [for (final d in result.docs) Address.fromJson(d.id, d.data())];
    return [
      ...all.where((a) => a.isDefault),
      ...all.where((a) => !a.isDefault),
    ];
  }

  Future<void> saveAddress(User user, String? id, Json values) async {
    if (id != null) return _addresses(user.id).doc(id).update(values);
    final isFirst = (await addresses(user.id)).isEmpty;
    await _addresses(user.id).add({...values, 'isDefault': isFirst});
  }

  Future<void> setDefaultAddress(User user, String id) async {
    final batch = _db.batch();
    for (final address in await addresses(user.id)) {
      batch.update(_addresses(user.id).doc(address.id), {
        'isDefault': address.id == id,
      });
    }
    await batch.commit();
  }

  Future<void> deleteAddress(User user, Address address) async {
    await _addresses(user.id).doc(address.id).delete();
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
  }) async {
    if (lines.length > maxOrderLines) {
      throw const AppError(
        'Нэг удаад $maxOrderLines хүртэл төрлийн мах захиална уу.',
      );
    }
    final bySeller = <String, List<CartLine>>{};
    for (final line in lines) {
      if (line.product.sellerId == buyer.id) {
        throw const AppError('Өөрийн зарыг худалдан авах боломжгүй.');
      }
      bySeller.putIfAbsent(line.product.sellerId, () => []).add(line);
    }

    await _transaction((txn) async {
      // Firestore-ийн гүйлгээнд бүх уншилт бичилтээс өмнө хийгдэнэ.
      final stock = <String, double>{};
      for (final CartLine(:product, :kg) in lines) {
        final latest = _activeProduct(await txn.get(_products.doc(product.id)));
        if (latest == null ||
            latest.price != product.price ||
            latest.name != product.name ||
            latest.stock < kg) {
          throw AppError(
            '"${product.name}" хүрэлцэхгүй эсвэл зар нь өөрчлөгдсөн байна.',
          );
        }
        stock[product.id] = latest.stock;
      }

      for (final MapEntry(key: sellerId, value: group) in bySeller.entries) {
        final order = _orders.doc();
        txn.set(order, {
          'buyerId': buyer.id,
          'buyerName': buyer.name,
          'sellerId': sellerId,
          'sellerName': group.first.product.sellerName,
          'address': address.text,
          'payMethod': payMethod,
          'deliveryFee': deliveryFee,
          'status': OrderStatus.pending.name,
          'createdAt': FieldValue.serverTimestamp(),
          'items': {
            for (final CartLine(:product, :kg) in group)
              product.id: {
                'name': product.name,
                'price': product.price,
                'kg': kg,
              },
          },
          'productIds': [for (final line in group) line.product.id],
        });
        for (final CartLine(:product, :kg) in group) {
          txn.update(_products.doc(product.id), {
            'stock': stock[product.id]! - kg,
            'lastOrderId': order.id,
          });
          if (clearCart) txn.delete(_cart(buyer.id).doc(product.id));
        }
      }
    });
  }

  /// Вэб дээр гүйлгээн доторх [AppError] ороогдож ирдэг тул хадгалж
  /// байгаад хэвээр нь дахин шиднэ.
  Future<void> _transaction(Future<void> Function(Transaction) body) async {
    AppError? failure;
    try {
      await _db.runTransaction((txn) async {
        failure = null;
        try {
          await body(txn);
        } on AppError catch (e) {
          failure = e;
          rethrow;
        }
      });
    } catch (_) {
      if (failure != null) throw failure!;
      rethrow;
    }
  }

  Query<Json> _ordersOf(User user, OrderScope scope) => switch (scope) {
    OrderScope.buyer => _orders.where('buyerId', isEqualTo: user.id),
    OrderScope.seller => _orders.where('sellerId', isEqualTo: user.id),
    OrderScope.all => _orders,
  };

  Future<List<Order>> orders(User user, OrderScope scope) async {
    final result = await _ordersOf(user, scope).get();
    return [for (final d in result.docs) Order.fromJson(d.id, d.data())]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<Order?> order(String id) async {
    final doc = await _orders.doc(id).get();
    return doc.exists ? Order.fromJson(doc.id, doc.data()!) : null;
  }

  /// Зөвшөөрөгдөх шилжилт: хүлээгдэж буй → батлагдсан/цуцлагдсан,
  /// батлагдсан → хүргэгдсэн/цуцлагдсан. Цуцлахад үлдэгдэл буцаж нэмэгдэнэ.
  Future<void> setOrderStatus(Order order, OrderStatus next) => _transaction((
    txn,
  ) async {
    final ref = _orders.doc(order.id);
    final latest = Order.fromJson(order.id, (await txn.get(ref)).data()!);
    final allowed = switch (latest.status) {
      OrderStatus.pending => const {
        OrderStatus.approved,
        OrderStatus.cancelled,
      },
      OrderStatus.approved => const {
        OrderStatus.delivered,
        OrderStatus.cancelled,
      },
      OrderStatus.delivered || OrderStatus.cancelled => const <OrderStatus>{},
    };
    if (!allowed.contains(next)) {
      throw const AppError('Захиалгын төлөвийг өөрчлөх боломжгүй.');
    }
    final stock = <String, double>{};
    if (next == OrderStatus.cancelled) {
      for (final item in latest.items) {
        final doc = await txn.get(_products.doc(item.productId));
        stock[item.productId] = Product.fromJson(doc.id, doc.data()!).stock;
      }
    }
    txn.update(ref, {'status': next.name});
    for (final item in latest.items) {
      if (stock[item.productId] case final current?) {
        txn.update(_products.doc(item.productId), {'stock': current + item.kg});
      }
    }
  });

  // -------------------------------------------------------------- Үнэлгээ

  Future<List<Review>> reviews({String? productId, String? userId}) async {
    Query<Json> query = _reviews;
    if (productId != null) {
      query = query.where('productId', isEqualTo: productId);
    }
    if (userId != null) query = query.where('userId', isEqualTo: userId);
    final result = await query.get();
    return [for (final d in result.docs) Review.fromJson(d.id, d.data())]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Зөвхөн хүргэгдсэн захиалгатай махыг үнэлнэ.
  Future<bool> canReview(User user, String productId) async =>
      await _deliveredOrder(user, productId) != null;

  Future<Order?> _deliveredOrder(User user, String productId) async =>
      (await orders(user, OrderScope.buyer))
          .where(
            (o) =>
                o.status == OrderStatus.delivered &&
                o.items.any((i) => i.productId == productId),
          )
          .firstOrNull;

  Future<void> saveReview(
    User user,
    String productId,
    int rating,
    String comment,
  ) async {
    final order = await _deliveredOrder(user, productId);
    if (order == null) {
      throw const AppError('Зөвхөн худалдан авсан махаа үнэлэх боломжтой.');
    }
    await _transaction((txn) async {
      final ref = _reviews.doc('${productId}_${user.id}');
      final old = await txn.get(ref);
      final product = await _readForRating(txn, productId);
      final oldRating = (old.data()?['rating'] as num?)?.toInt() ?? 0;
      txn.set(ref, {
        'productId': productId,
        'productName': product.name,
        'userId': user.id,
        'userName': user.name,
        'orderId': order.id,
        'rating': rating,
        'comment': comment.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      txn.update(_products.doc(productId), {
        'ratingSum': product.ratingSum - oldRating + rating,
        'ratingCount': product.reviewCount + (old.exists ? 0 : 1),
      });
    });
  }

  Future<void> deleteReview(Review review) => _transaction((txn) async {
    final ref = _reviews.doc(review.id);
    final old = await txn.get(ref);
    if (!old.exists) return;
    final product = await _readForRating(txn, review.productId);
    txn.delete(ref);
    txn.update(_products.doc(review.productId), {
      'ratingSum': product.ratingSum - (old.data()!['rating'] as num).toInt(),
      'ratingCount': product.reviewCount - 1,
    });
  });

  Future<Product> _readForRating(Transaction txn, String productId) async {
    final doc = await txn.get(_products.doc(productId));
    return Product.fromJson(doc.id, doc.data()!);
  }
}
