import 'package:material_ui/material_ui.dart';

import '../features/app_blocking/presentation/home_screen.dart';
import '../features/installed_apps/presentation/installed_apps_screen.dart';
import '../features/permissions/presentation/permissions_screen.dart';
import '../features/schedules/presentation/schedules_screen.dart';
import 'app_dependencies.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const installedApps = '/installed-apps';
  static const schedules = '/schedules';
  static const permissions = '/permissions';

  static Map<String, WidgetBuilder> build(AppDependencies deps) => {
    home: (_) => HomeScreen(
      blockingController: deps.blockingController,
      permissionsController: deps.permissionsController,
    ),
    installedApps: (_) => InstalledAppsScreen(
      repository: deps.installedAppsRepository,
      blockingController: deps.blockingController,
    ),
    schedules: (_) => SchedulesScreen(
      repository: deps.schedulesRepository,
      blockingController: deps.blockingController,
      permissionsController: deps.permissionsController,
    ),
    permissions: (_) =>
        PermissionsScreen(controller: deps.permissionsController),
  };
}
