import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'constants.dart';
import 'data/database.dart';
import 'data/repository.dart';
import 'screens/admin_screen.dart';
import 'screens/auth_screens.dart';
import 'screens/catalog_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final app = AppState(Repository(await openAppDatabase()));
  await app.restore();
  runApp(MakhMarketApp(app));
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
