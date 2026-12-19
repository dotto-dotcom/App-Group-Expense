import 'package:firebase_core/firebase_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/format.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'features/activity/notification_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initLocaleFormatting();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final themeController = ThemeController();
  await themeController.load();

  await NotificationService.instance.init();

  runApp(
    ChangeNotifierProvider<ThemeController>.value(
      value: themeController,
      child: GroupExpenseApp(router: createRouter(AuthStateNotifier())),
    ),
  );
}

class GroupExpenseApp extends StatelessWidget {
  final GoRouter router;

  const GroupExpenseApp({super.key, required this.router});

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();

    return MaterialApp.router(
      title: 'Chia tiền nhóm',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeController.mode,
      routerConfig: router,
    );
  }
}
