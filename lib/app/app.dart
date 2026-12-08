import 'package:material_ui/material_ui.dart';

import 'app_dependencies.dart';
import 'app_routes.dart';

class AppBlockerApp extends StatelessWidget {
  const AppBlockerApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'App Blocker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      initialRoute: AppRoutes.home,
      routes: AppRoutes.build(dependencies),
    );
  }
}
