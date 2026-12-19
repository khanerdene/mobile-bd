import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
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

  List<StreamSubscription<Object?>> _changes = const [];
  Timer? _pendingRefresh;

  Future<void> restore() => _call(() async => _start(await repo.currentUser()));

  Future<void> login(String email, String password) =>
      _call(() async => _start(await repo.login(email, password)));

  Future<void> register(String name, String email, String password) =>
      _call(() async => _start(await repo.register(name, email, password)));

  Future<void> logout() => _call(() async {
    _stopWatching();
    await repo.logout();
    await _start(null);
  });

  /// Өгөгдөл өөрчлөх үйлдлийг ажиллуулаад дэлгэцүүдийг шинэчилнэ.
  Future<void> run(Future<void> Function(Repository repo, User user) action) =>
      _call(() async {
        await action(repo, _user!);
        await _refresh();
      });

  Future<void> _start(User? user) async {
    _stopWatching();
    _user = user;
    await _refresh();
    if (user != null) _watch(user);
  }

  /// Өөр төхөөрөмжөөс орсон өөрчлөлтийг (захиалгын төлөв г.м) шууд харуулна.
  void _watch(User user) {
    _changes = [
      for (final stream in repo.changes(user))
        // Эхний утга нь одоогийн төлөв тул алгасна.
        stream
            .skip(1)
            .listen(
              (_) => _refreshSoon(),
              onError: (Object e) => debugPrint('$e'),
            ),
    ];
  }

  void _refreshSoon() {
    _pendingRefresh?.cancel();
    _pendingRefresh = Timer(const Duration(milliseconds: 300), () async {
      try {
        await _refresh();
      } catch (e) {
        debugPrint('$e');
      }
    });
  }

  void _stopWatching() {
    _pendingRefresh?.cancel();
    for (final change in _changes) {
      change.cancel();
    }
    _changes = const [];
  }

  Future<void> _refresh() async {
    final id = _user?.id;
    if (id == null) {
      cart = const [];
    } else {
      final (user, lines) = await (repo.userById(id), repo.cart(id)).wait;
      // Уншиж байх хооронд гарсан эсвэл өөр хүн нэвтэрсэн бол орхино.
      if (_user?.id != id) return;
      _user = user ?? _user;
      cart = lines;
    }
    revision++;
    notifyListeners();
  }

  Future<void> _call(Future<void> Function() action) async {
    try {
      await action().timeout(const Duration(seconds: 20));
    } on FirebaseException catch (e) {
      throw AppError.firebase(e);
    } on TimeoutException {
      throw const AppError(
        'Сервер хариу өгсөнгүй. Интернэт холболтоо шалгана уу.',
      );
    }
  }

  @override
  void dispose() {
    _stopWatching();
    super.dispose();
  }
}
