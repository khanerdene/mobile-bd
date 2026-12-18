import 'package:flutter_test/flutter_test.dart';
import 'package:makh_market/data/database.dart';
import 'package:makh_market/data/models.dart';
import 'package:makh_market/data/repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late Repository repo;

  setUp(() async {
    db = await openDatabaseWith(databaseFactoryFfi, inMemoryDatabasePath);
    repo = Repository(db);
  });
  tearDown(() => db.close());

  Matcher fails() => throwsA(isA<AppError>());

  Future<Product> find(String name) async =>
      (await repo.products(search: name)).first;

  test('бүртгүүлэх, нэвтрэх, гарах', () async {
    final user = await repo.register('Болд', ' Bold@Test.com ', 'secret1');
    expect(user.email, 'bold@test.com');
    expect((await repo.currentUser())!.id, user.id);

    await repo.logout();
    expect(await repo.currentUser(), isNull);

    expect((await repo.login('BOLD@test.com', 'secret1')).id, user.id);
    await expectLater(repo.login('bold@test.com', 'wrong'), fails());
    await expectLater(repo.login('none@test.com', 'secret1'), fails());
    await expectLater(repo.register('Б', 'bold@test.com', 'secret2'), fails());

    final row = (await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [user.id],
    )).first;
    expect(row['password_hash'], isNot(contains('secret1')));
  });

  test('нууц үг солих', () async {
    final user = await repo.login('test@test.com', demoPassword);
    await expectLater(repo.changePassword(user, 'wrong', 'newpass'), fails());
    await repo.changePassword(user, demoPassword, 'newpass');
    await expectLater(repo.login(user.email, demoPassword), fails());
    await repo.login(user.email, 'newpass');
  });

  test('кирилл хайлт, шүүлт, эрэмбэ', () async {
    expect(await repo.products(search: 'ҮХРИЙН'), hasLength(2));
    final sheep = await repo.products(type: 'Хонь', sort: ProductSort.priceAsc);
    expect(sheep.map((p) => p.price), [18000, 21000]);
  });

  test('захиалга: үлдэгдэл, худалдагчаар хуваах, төлөв, үнэлгээ', () async {
    final buyer = await repo.login('test@test.com', demoPassword);
    final seller = await repo.login('seller@test.com', demoPassword);
    final address = (await repo.addresses(buyer.id)).first;
    final goat = await find('Ямааны');
    final sheep = await find('Хонины гуя');

    await repo.addToCart(buyer, goat, 2.5);
    await repo.addToCart(buyer, sheep, 30);
    await expectLater(repo.addToCart(buyer, sheep, 0.5), fails());
    await expectLater(repo.addToCart(seller, goat, 1), fails());

    final before = (await repo.orders(buyer, OrderScope.buyer)).length;
    await repo.placeOrder(
      buyer,
      await repo.cart(buyer.id),
      address,
      'MonPay',
      clearCart: true,
    );
    expect(await repo.cart(buyer.id), isEmpty);
    expect((await find('Ямааны')).stock, 57.5);
    expect(await repo.orders(buyer, OrderScope.buyer), hasLength(before + 2));

    final order = (await repo.orders(seller, OrderScope.seller)).first;
    expect(order.total, 15500 * 2.5 + 7000);
    await expectLater(
      repo.setOrderStatus(seller, order, OrderStatus.delivered),
      fails(),
    );
    await expectLater(
      repo.setOrderStatus(buyer, order, OrderStatus.approved),
      fails(),
    );
    await repo.setOrderStatus(seller, order, OrderStatus.approved);
    await expectLater(repo.saveReview(buyer, goat.id, 5, ''), fails());
    await repo.setOrderStatus(seller, order, OrderStatus.delivered);
    await repo.saveReview(buyer, goat.id, 4, 'Сайн');
    await repo.saveReview(buyer, goat.id, 5, 'Маш сайн');
    final rated = await find('Ямааны');
    expect((rated.rating, rated.reviewCount), (5, 1));
  });

  test(
    'хүрэлцэхгүй бол бүх захиалга буцна, цуцлахад үлдэгдэл нэмэгдэнэ',
    () async {
      final buyer = await repo.login('test@test.com', demoPassword);
      final seller = await repo.login('seller@test.com', demoPassword);
      final address = (await repo.addresses(buyer.id)).first;
      final goat = await find('Ямааны');
      final sheep = await find('Хонины гуя');

      await expectLater(
        repo.placeOrder(
          buyer,
          [CartLine(goat, 1), CartLine(sheep, 999)],
          address,
          'QPay',
          clearCart: false,
        ),
        fails(),
      );
      expect((await find('Ямааны')).stock, 60);

      await repo.placeOrder(
        buyer,
        [CartLine(goat, 10)],
        address,
        'QPay',
        clearCart: false,
      );
      final order = (await repo.orders(seller, OrderScope.seller)).first;
      await repo.setOrderStatus(seller, order, OrderStatus.cancelled);
      await expectLater(
        repo.setOrderStatus(seller, order, OrderStatus.cancelled),
        fails(),
      );
      expect((await find('Ямааны')).stock, 60);
    },
  );

  test('худалдагчийн эрхийг зөвхөн админ олгоно', () async {
    final admin = await repo.login('admin@test.com', demoPassword);
    var user = await repo.register('Шинэ', 'new@test.com', 'secret1');
    final values = {
      'name': 'Тахиа',
      'type': 'Тахиа',
      'price': 12000,
      'stock': 10.0,
      'location': 'Төв аймаг',
      'description': 'Шинэ',
    };
    await expectLater(repo.saveProduct(user, null, values), fails());
    await repo.requestSeller(user, 'Төв аймаг', '99112233');
    await expectLater(repo.decideSeller(user, user.id, approve: true), fails());
    await repo.decideSeller(admin, user.id, approve: true);
    user = (await repo.userById(user.id))!;
    await repo.saveProduct(user, null, values);

    final product = await find('Тахиа');
    final other = await repo.login('seller@test.com', demoPassword);
    await repo.deleteProduct(other, product.id);
    expect(await repo.product(product.id), isNotNull);
    await repo.deleteProduct(admin, product.id);
    expect(await repo.product(product.id), isNull);
  });
}
