import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makh_market/data/models.dart' as m;
import 'package:makh_market/data/repository.dart';

void main() {
  test('захиалгын дүн, жин, дугаарыг бараануудаас тооцно', () {
    final order = m.Order.fromJson('abcdef123', {
      'buyerId': 'b',
      'buyerName': 'Б',
      'sellerId': 's',
      'sellerName': 'С',
      'address': 'УБ',
      'payMethod': 'QPay',
      'deliveryFee': 7000,
      'status': 'pending',
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(0),
      // Бүхэл тоо платформоос хамаарч int эсвэл double ирж болно.
      'items': {
        'p1': {'name': 'Үхэр', 'price': 15500, 'kg': 2.5},
        'p2': {'name': 'Хонь', 'price': 18000.0, 'kg': 2},
      },
    });
    expect(order.subtotal, 38750 + 36000);
    expect(order.total, 81750);
    expect(order.totalKg, 4.5);
    expect(order.number, 'ABCDEF');
  });

  test('Firebase-ийн алдаа монгол мессеж болно', () {
    String message(String code) => AppError.firebase(
      FirebaseException(plugin: 'test', code: code),
    ).message;
    expect(message('invalid-credential'), contains('нууц үг буруу'));
    expect(message('permission-denied'), contains('эрх'));
    expect(message('something-new'), contains('something-new'));
  });
}
