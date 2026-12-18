import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// Нэвтэрсэн хэрэглэгч, сагсыг хадгалж, өгөгдөл өөрчлөгдсөнийг мэдэгдэнэ.
class AppState extends ChangeNotifier {
  AppState(this.repo);
  final Repository repo;

  User? _user;
  User? get user => _user;

  List<CartLine> cart = const [];

  /// Өгөгдөл өөрчлөгдөх бүрд нэмэгдэж, `Loader`-уудыг дахин уншуулна.
  int revision = 0;

  Future<void> restore() async {
    _user = await repo.currentUser();
    await _refresh();
  }

  Future<void> login(String email, String password) async {
    _user = await repo.login(email, password);
    await _refresh();
  }

  Future<void> register(String name, String email, String password) async {
    _user = await repo.register(name, email, password);
    await _refresh();
  }

  Future<void> logout() async {
    await repo.logout();
    _user = null;
    await _refresh();
  }

  /// Өгөгдөл өөрчлөх үйлдлийг ажиллуулаад дэлгэцүүдийг шинэчилнэ.
  Future<void> run(
    Future<void> Function(Repository repo, User user) action,
  ) async {
    await action(repo, _user!);
    await _refresh();
  }

  Future<void> _refresh() async {
    final id = _user?.id;
    if (id != null) _user = await repo.userById(id);
    cart = id == null ? const [] : await repo.cart(id);
    revision++;
    notifyListeners();
  }
}
