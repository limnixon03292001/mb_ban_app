import 'package:material_ui/material_ui.dart';

import '../features/installed_apps/presentation/installed_apps_screen.dart';
import '../features/permissions/presentation/permissions_screen.dart';
import 'app_dependencies.dart';
import 'start_gate.dart';

abstract final class AppRoutes {
  static const home = '/';
  static const chooseApps = '/choose-apps';
  static const permissions = '/permissions';

  static Map<String, WidgetBuilder> build(AppDependencies deps) => {
    // Onboarding on first launch, otherwise the main app.
    home: (_) => StartGate(deps: deps),
    chooseApps: (_) => InstalledAppsScreen(
      repository: deps.installedAppsRepository,
      catalogRepository: deps.gameCatalogRepository,
      blockingController: deps.blockingController,
    ),
    permissions: (_) =>
        PermissionsScreen(controller: deps.permissionsController),
  };
}
