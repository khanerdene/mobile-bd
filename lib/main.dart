import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'constants.dart';
import 'data/firebase.dart';
import 'screens/admin_screen.dart';
import 'screens/auth_screens.dart';
import 'screens/catalog_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StartupApp());
}

/// Firebase-тэй холбогдож, нэвтрэлтийг сэргээгээд аппыг нээнэ.
class StartupApp extends StatefulWidget {
  const StartupApp({super.key});

  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  AppState? _app;
  late Future<void> _ready = _connect();

  Future<void> _connect() async {
    final app = _app ??= AppState(await connectFirebase());
    await app.restore();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _ready,
    builder: (context, snapshot) {
      final done = snapshot.connectionState == ConnectionState.done;
      if (done && !snapshot.hasError) return MakhMarketApp(_app!);
      return MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Scaffold(
          body: !done
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EmptyView(Icons.cloud_off, '${snapshot.error}'),
                    FilledButton(
                      onPressed: () => setState(() => _ready = _connect()),
                      child: const Text('Дахин оролдох'),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}

class MakhMarketApp extends StatelessWidget {
  const MakhMarketApp(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: app,
    child: Builder(
      builder: (context) {
        final user = context.select((AppState s) => s.user);
        return MaterialApp(
          // Хэрэглэгч солигдоход бүх нээлттэй дэлгэцийг хаана.
          key: ValueKey(user?.id),
          title: appName,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          // Өргөн дэлгэц (вэб, Windows) дээр утасны өргөнөөр харуулна.
          builder: (context, child) => ColoredBox(
            color: AppColors.line,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: child,
              ),
            ),
          ),
          home: switch (user) {
            null => const LoginScreen(),
            _ when user.isAdmin => const AdminScreen(),
            _ => const CatalogScreen(),
          },
        );
      },
    ),
  );
}
