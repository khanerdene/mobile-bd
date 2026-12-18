import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWeb;

import 'password.dart';

/// Туршилтын бүх бүртгэлийн нууц үг.
const demoPassword = '123456';

/// Платформд тохирох SQLite хувилбарыг сонгоно.
DatabaseFactory _platformFactory() {
  if (kIsWeb) return databaseFactoryFfiWeb;
  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux) {
    sqfliteFfiInit();
    return databaseFactoryFfi;
  }
  return databaseFactory;
}

Future<Database> openAppDatabase() async {
  final factory = _platformFactory();
  final path = kIsWeb
      ? 'makh_market.db'
      : p.join(await factory.getDatabasesPath(), 'makh_market.db');
  return openDatabaseWith(factory, path);
}

Future<Database> openDatabaseWith(DatabaseFactory factory, String path) =>
    factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: path != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          for (final sql in _schema) {
            await db.execute(sql);
          }
          await _seed(db);
        },
      ),
    );

const _schema = [
  '''
  CREATE TABLE users(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    is_admin INTEGER NOT NULL DEFAULT 0,
    seller_status TEXT NOT NULL DEFAULT 'none',
    seller_location TEXT,
    seller_phone TEXT,
    pay_method TEXT NOT NULL DEFAULT 'QPay',
    notify_delivery INTEGER NOT NULL DEFAULT 1,
    notify_new INTEGER NOT NULL DEFAULT 0
  )''',
  '''
  CREATE TABLE session(
    id INTEGER PRIMARY KEY CHECK (id = 1),
    user_id INTEGER NOT NULL REFERENCES users(id)
  )''',
  '''
  CREATE TABLE products(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    seller_id INTEGER NOT NULL REFERENCES users(id),
    name TEXT NOT NULL,
    type TEXT NOT NULL,
    price INTEGER NOT NULL CHECK (price > 0),
    stock REAL NOT NULL CHECK (stock >= 0),
    location TEXT NOT NULL,
    description TEXT NOT NULL,
    image BLOB,
    deleted INTEGER NOT NULL DEFAULT 0
  )''',
  '''
  CREATE TABLE cart_items(
    user_id INTEGER NOT NULL REFERENCES users(id),
    product_id INTEGER NOT NULL REFERENCES products(id),
    kg REAL NOT NULL CHECK (kg > 0),
    PRIMARY KEY (user_id, product_id)
  )''',
  '''
  CREATE TABLE addresses(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL REFERENCES users(id),
    name TEXT NOT NULL,
    phone TEXT NOT NULL,
    city TEXT NOT NULL,
    detail TEXT NOT NULL,
    is_default INTEGER NOT NULL DEFAULT 0
  )''',
  '''
  CREATE TABLE orders(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    buyer_id INTEGER NOT NULL REFERENCES users(id),
    seller_id INTEGER NOT NULL REFERENCES users(id),
    address TEXT NOT NULL,
    pay_method TEXT NOT NULL,
    subtotal INTEGER NOT NULL,
    delivery_fee INTEGER NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending',
    created_at INTEGER NOT NULL
  )''',
  '''
  CREATE TABLE order_items(
    order_id INTEGER NOT NULL REFERENCES orders(id),
    product_id INTEGER NOT NULL REFERENCES products(id),
    name TEXT NOT NULL,
    price INTEGER NOT NULL,
    kg REAL NOT NULL,
    PRIMARY KEY (order_id, product_id)
  )''',
  '''
  CREATE TABLE reviews(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    product_id INTEGER NOT NULL REFERENCES products(id),
    user_id INTEGER NOT NULL REFERENCES users(id),
    rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    UNIQUE (product_id, user_id)
  )''',
];

/// Анх суулгахад үүсэх туршилтын өгөгдөл.
Future<void> _seed(Database db) async {
  final hash = await hashPassword(demoPassword);
  final now = DateTime.now().millisecondsSinceEpoch;

  Future<int> user(
    String name,
    String email, [
    Map<String, Object?> extra = const {},
  ]) => db.insert('users', {
    'name': name,
    'email': email,
    'password_hash': hash,
    ...extra,
  });

  Map<String, Object?> seller(String status, String location, String phone) => {
    'seller_status': status,
    'seller_location': location,
    'seller_phone': phone,
  };

  await user('Админ', 'admin@test.com', {'is_admin': 1});
  final dorj = await user(
    'Дорж',
    'seller@test.com',
    seller('approved', 'Төв аймаг', '99110011'),
  );
  final sarnai = await user(
    'Сарнай',
    'seller2@test.com',
    seller('approved', 'Архангай аймаг', '88110022'),
  );
  final batbold = await user('Батболд', 'test@test.com');
  final tuya = await user('Туяа', 'tuya@test.com');
  await user(
    'Ганбаатар',
    'pending@test.com',
    seller('pending', 'Хэнтий аймаг', '95110033'),
  );

  Future<int> product(
    int sellerId,
    String name,
    String type,
    int price,
    double stock,
    String location,
    String description,
  ) => db.insert('products', {
    'seller_id': sellerId,
    'name': name,
    'type': type,
    'price': price,
    'stock': stock,
    'location': location,
    'description': description,
  });

  final beef = await product(
    dorj,
    'Үхрийн мах',
    'Үхэр',
    25000,
    80,
    'Төв аймаг',
    'Бэлчээрийн үхрийн ястай мах. Шөл, хуурганд тохиромжтой.',
  );
  await product(
    dorj,
    'Үхрийн цул мах',
    'Үхэр',
    32500,
    45,
    'Дархан хот',
    'Ясгүй, цэвэрлэсэн цул мах. Бууз, хуушуурт тохиромжтой.',
  );
  final mutton = await product(
    sarnai,
    'Хонины мах',
    'Хонь',
    18000,
    120,
    'Архангай аймаг',
    'Хангайн бэлчээрийн хонины ястай мах.',
  );
  await product(
    sarnai,
    'Хонины гуя',
    'Хонь',
    21000,
    30,
    'Архангай аймаг',
    'Бүтэн гуя. Шарах, жигнэхэд тохиромжтой.',
  );
  await product(
    dorj,
    'Ямааны мах',
    'Ямаа',
    15500,
    60,
    'Өмнөговь аймаг',
    'Говийн ямааны өөх багатай мах.',
  );
  final horse = await product(
    sarnai,
    'Адууны мах',
    'Адуу',
    17000,
    90,
    'Сүхбаатар аймаг',
    'Өвлийн идшинд тохиромжтой адууны мах.',
  );
  await product(
    sarnai,
    'Тэмээний мах',
    'Тэмээ',
    16000,
    40,
    'Дундговь аймаг',
    'Говийн тэмээний ястай мах.',
  );

  await db.insert('addresses', {
    'user_id': batbold,
    'name': 'Батболд',
    'phone': '99001122',
    'city': 'Улаанбаатар хот',
    'detail': '50-р байр, 10 тоот',
    'is_default': 1,
  });

  Future<void> order(
    int buyer,
    int sellerId,
    int productId,
    String name,
    int price,
    double kg,
  ) async {
    final id = await db.insert('orders', {
      'buyer_id': buyer,
      'seller_id': sellerId,
      'address': 'Улаанбаатар хот, 50-р байр, 10 тоот',
      'pay_method': 'QPay',
      'subtotal': (price * kg).round(),
      'delivery_fee': 7000,
      'status': 'delivered',
      'created_at': now - const Duration(days: 3).inMilliseconds,
    });
    await db.insert('order_items', {
      'order_id': id,
      'product_id': productId,
      'name': name,
      'price': price,
      'kg': kg,
    });
  }

  await order(batbold, dorj, beef, 'Үхрийн мах', 25000, 3);
  await order(tuya, dorj, beef, 'Үхрийн мах', 25000, 2);
  await order(tuya, sarnai, mutton, 'Хонины мах', 18000, 5);
  await order(tuya, sarnai, horse, 'Адууны мах', 17000, 4);

  Future<void> review(int productId, int rating, String comment) =>
      db.insert('reviews', {
        'product_id': productId,
        'user_id': tuya,
        'rating': rating,
        'comment': comment,
        'created_at': now - const Duration(days: 1).inMilliseconds,
      });

  await review(beef, 5, 'Шинэхэн мах байна, хүргэлт хурдан.');
  await review(mutton, 4, 'Амттай, чанартай.');
  await review(horse, 5, '');
}
