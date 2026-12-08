import '../core/platform/native_bridge.dart';
import '../features/app_blocking/data/blocking_repository.dart';
import '../features/app_blocking/presentation/blocking_controller.dart';
import '../features/installed_apps/data/installed_apps_repository.dart';
import '../features/permissions/data/permissions_repository.dart';
import '../features/permissions/presentation/permissions_controller.dart';
import '../features/schedules/data/schedules_repository.dart';

/// Creates the object graph once at startup (manual DI, no package needed).
class AppDependencies {
  AppDependencies._({
    required this.blockingController,
    required this.permissionsController,
    required this.installedAppsRepository,
    required this.schedulesRepository,
  });

  factory AppDependencies.create({NativeBridge? bridge}) {
    final nativeBridge = bridge ?? NativeBridge();
    return AppDependencies._(
      blockingController: BlockingController(BlockingRepository(nativeBridge)),
      permissionsController: PermissionsController(
        PermissionsRepository(nativeBridge),
      ),
      installedAppsRepository: InstalledAppsRepository(nativeBridge),
      schedulesRepository: SchedulesRepository(nativeBridge),
    );
  }

  final BlockingController blockingController;
  final PermissionsController permissionsController;
  final InstalledAppsRepository installedAppsRepository;
  final SchedulesRepository schedulesRepository;
}
