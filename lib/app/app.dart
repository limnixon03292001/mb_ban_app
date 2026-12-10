import 'package:material_ui/material_ui.dart';

import '../features/subscription/presentation/premium_scope.dart';
import 'app_dependencies.dart';
import 'app_routes.dart';
import 'app_theme.dart';

class AppBlockerApp extends StatelessWidget {
  const AppBlockerApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    // Above the navigator, so every screen and dialog can check Premium.
    return PremiumScope(
      controller: dependencies.premiumController,
      child: MaterialApp(
        title: 'App Blocker',
        theme: buildAppTheme(),
        initialRoute: AppRoutes.home,
        routes: AppRoutes.build(dependencies),
      ),
    );
  }
}
