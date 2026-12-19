import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show Blob, Timestamp;

typedef Json = Map<String, dynamic>;

/// Серверийн цаг хараахан ирээгүй бол одоогийн цагийг авна.
DateTime _date(Object? value) =>
    value is Timestamp ? value.toDate() : DateTime.now();

double _double(Object? value) => (value as num).toDouble();
int _int(Object? value) => (value as num).toInt();

enum SellerStatus { none, pending, approved, rejected }

class User {
  User.fromJson(this.id, Json json)
    : name = json['name'] as String,
      email = json['email'] as String,
      isAdmin = json['isAdmin'] == true,
      sellerStatus = SellerStatus.values.byName(json['sellerStatus'] as String),
      sellerLocation = json['sellerLocation'] as String?,
      sellerPhone = json['sellerPhone'] as String?,
      payMethod = json['payMethod'] as String,
      notifyDelivery = json['notifyDelivery'] == true,
      notifyNew = json['notifyNew'] == true;

  final String id;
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
  Product.fromJson(this.id, Json json)
    : sellerId = json['sellerId'] as String,
      sellerName = json['sellerName'] as String,
      name = json['name'] as String,
      type = json['type'] as String,
      price = _int(json['price']),
      stock = _double(json['stock']),
      location = json['location'] as String,
      description = json['description'] as String,
      image = (json['image'] as Blob?)?.bytes,
      ratingSum = _int(json['ratingSum']),
      reviewCount = _int(json['ratingCount']),
      deleted = json['deleted'] == true,
      createdAt = _date(json['createdAt']);

  final String id;
  final String sellerId;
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
  final int ratingSum;
  final int reviewCount;
  final bool deleted;
  final DateTime createdAt;

  double get rating => reviewCount == 0 ? 0 : ratingSum / reviewCount;
}

class CartLine {
  const CartLine(this.product, this.kg);

  final Product product;
  final double kg;

  int get total => (product.price * kg).round();
}

class Address {
  Address.fromJson(this.id, Json json)
    : name = json['name'] as String,
      phone = json['phone'] as String,
      city = json['city'] as String,
      detail = json['detail'] as String,
      isDefault = json['isDefault'] == true;

  final String id;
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
  Order.fromJson(this.id, Json json)
    : buyerId = json['buyerId'] as String,
      buyerName = json['buyerName'] as String,
      sellerId = json['sellerId'] as String,
      sellerName = json['sellerName'] as String,
      address = json['address'] as String,
      payMethod = json['payMethod'] as String,
      fee = _int(json['deliveryFee']),
      status = OrderStatus.values.byName(json['status'] as String),
      createdAt = _date(json['createdAt']),
      items = [
        for (final MapEntry(:key, :value) in (json['items'] as Map).entries)
          OrderItem.fromJson(key as String, value as Map),
      ];

  final String id;
  final String buyerId;
  final String buyerName;
  final String sellerId;
  final String sellerName;
  final String address;
  final String payMethod;
  final int fee;
  final OrderStatus status;
  final DateTime createdAt;
  final List<OrderItem> items;

  int get subtotal => items.fold(0, (sum, i) => sum + i.total);
  int get total => subtotal + fee;
  double get totalKg => items.fold(0, (sum, i) => sum + i.kg);

  /// Хэрэглэгчид харуулах богино дугаар.
  String get number => id.substring(0, 6).toUpperCase();
}

class OrderItem {
  OrderItem.fromJson(this.productId, Map<dynamic, dynamic> json)
    : name = json['name'] as String,
      price = _int(json['price']),
      kg = _double(json['kg']);

  final String productId;
  final String name;
  final int price;
  final double kg;

  int get total => (price * kg).round();
}

class Review {
  Review.fromJson(this.id, Json json)
    : productId = json['productId'] as String,
      productName = json['productName'] as String,
      userId = json['userId'] as String,
      userName = json['userName'] as String,
      rating = _int(json['rating']),
      comment = json['comment'] as String,
      createdAt = _date(json['createdAt']);

  final String id;
  final String productId;
  final String productName;
  final String userId;
  final String userName;
  final int rating;
  final String comment;
  final DateTime createdAt;
}
