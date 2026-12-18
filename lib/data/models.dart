import 'dart:typed_data';

typedef DbRow = Map<String, Object?>;

DateTime _date(Object? ms) => DateTime.fromMillisecondsSinceEpoch(ms as int);

enum SellerStatus { none, pending, approved, rejected }

class User {
  User.fromRow(DbRow r)
    : id = r['id'] as int,
      name = r['name'] as String,
      email = r['email'] as String,
      isAdmin = r['is_admin'] == 1,
      sellerStatus = SellerStatus.values.byName(r['seller_status'] as String),
      sellerLocation = r['seller_location'] as String?,
      sellerPhone = r['seller_phone'] as String?,
      payMethod = r['pay_method'] as String,
      notifyDelivery = r['notify_delivery'] == 1,
      notifyNew = r['notify_new'] == 1;

  final int id;
  final String name;
  final String email;
  final bool isAdmin;
  final SellerStatus sellerStatus;
  final String? sellerLocation;
  final String? sellerPhone;
  final String payMethod;
  final bool notifyDelivery;
  final bool notifyNew;

  bool get isSeller => sellerStatus == SellerStatus.approved;
}

class Product {
  Product.fromRow(DbRow r)
    : id = r['id'] as int,
      sellerId = r['seller_id'] as int,
      sellerName = r['seller_name'] as String,
      name = r['name'] as String,
      type = r['type'] as String,
      price = r['price'] as int,
      stock = (r['stock'] as num).toDouble(),
      location = r['location'] as String,
      description = r['description'] as String,
      image = r['image'] as Uint8List?,
      rating = (r['rating'] as num?)?.toDouble() ?? 0,
      reviewCount = r['review_count'] as int;

  final int id;
  final int sellerId;
  final String sellerName;
  final String name;
  final String type;

  /// 1 кг-ын үнэ (₮).
  final int price;

  /// Үлдэгдэл (кг).
  final double stock;
  final String location;
  final String description;
  final Uint8List? image;
  final double rating;
  final int reviewCount;
}

class CartLine {
  const CartLine(this.product, this.kg);

  final Product product;
  final double kg;

  int get total => (product.price * kg).round();
}

class Address {
  Address.fromRow(DbRow r)
    : id = r['id'] as int,
      name = r['name'] as String,
      phone = r['phone'] as String,
      city = r['city'] as String,
      detail = r['detail'] as String,
      isDefault = r['is_default'] == 1;

  final int id;
  final String name;
  final String phone;
  final String city;
  final String detail;
  final bool isDefault;

  String get text => '$name, $phone\n$city, $detail';
}

enum OrderStatus {
  pending('Хүлээгдэж буй'),
  approved('Батлагдсан'),
  delivered('Хүргэгдсэн'),
  cancelled('Цуцлагдсан');

  const OrderStatus(this.label);
  final String label;
}

class Order {
  Order.fromRow(DbRow r, this.items)
    : id = r['id'] as int,
      buyerId = r['buyer_id'] as int,
      buyerName = r['buyer_name'] as String,
      sellerId = r['seller_id'] as int,
      sellerName = r['seller_name'] as String,
      address = r['address'] as String,
      payMethod = r['pay_method'] as String,
      subtotal = r['subtotal'] as int,
      fee = r['delivery_fee'] as int,
      status = OrderStatus.values.byName(r['status'] as String),
      createdAt = _date(r['created_at']);

  final int id;
  final int buyerId;
  final String buyerName;
  final int sellerId;
  final String sellerName;
  final String address;
  final String payMethod;
  final int subtotal;
  final int fee;
  final OrderStatus status;
  final DateTime createdAt;
  final List<OrderItem> items;

  int get total => subtotal + fee;
  double get totalKg => items.fold(0, (sum, i) => sum + i.kg);
  String get number => '${10000 + id}';
}

class OrderItem {
  OrderItem.fromRow(DbRow r)
    : productId = r['product_id'] as int,
      name = r['name'] as String,
      price = r['price'] as int,
      kg = (r['kg'] as num).toDouble();

  final int productId;
  final String name;
  final int price;
  final double kg;

  int get total => (price * kg).round();
}

class Review {
  Review.fromRow(DbRow r)
    : id = r['id'] as int,
      productId = r['product_id'] as int,
      productName = r['product_name'] as String,
      userId = r['user_id'] as int,
      userName = r['user_name'] as String,
      rating = r['rating'] as int,
      comment = r['comment'] as String,
      createdAt = _date(r['created_at']);

  final int id;
  final int productId;
  final String productName;
  final int userId;
  final String userName;
  final int rating;
  final String comment;
  final DateTime createdAt;
}
