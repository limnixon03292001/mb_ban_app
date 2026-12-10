import 'package:flutter/foundation.dart';

import '../core/platform/native_bridge.dart';
import '../features/account/data/auth_service.dart';
import '../features/account/data/firebase_auth_service.dart';
import '../features/app_blocking/data/blocking_repository.dart';
import '../features/app_blocking/presentation/blocking_controller.dart';
import '../features/games/data/game_catalog_repository.dart';
import '../features/games/presentation/detected_games_controller.dart';
import '../features/installed_apps/data/installed_apps_repository.dart';
import '../features/permissions/data/permissions_repository.dart';
import '../features/permissions/presentation/permissions_controller.dart';
import '../features/schedules/data/schedules_repository.dart';
import '../features/schedules/presentation/schedules_controller.dart';
import '../features/subscription/data/firestore_trial_service.dart';
import '../features/subscription/data/revenuecat_subscription_service.dart';
import '../features/subscription/data/subscription_service.dart';
import '../features/subscription/data/trial_service.dart';
import '../features/subscription/presentation/premium_controller.dart';

/// Creates the object graph once at startup (manual DI, no package needed).
class AppDependencies {
  AppDependencies._({
    required this.blockingController,
    required this.permissionsController,
    required this.schedulesController,
    required this.detectedGamesController,
    required this.installedAppsRepository,
    required this.gameCatalogRepository,
    required this.premiumController,
  });

  /// [subscriptions], [auth] and [trials] default to RevenueCat and Firebase;
  /// tests pass fakes.
  factory AppDependencies.create({
    NativeBridge? bridge,
    SubscriptionService? subscriptions,
    AuthService? auth,
    TrialService? trials,
    bool unlockWithoutKeys = kDebugMode,
  }) {
    final nativeBridge = bridge ?? NativeBridge();
    final installedApps = InstalledAppsRepository(nativeBridge);
    final gameCatalog = GameCatalogRepository();
    return AppDependencies._(
      blockingController: BlockingController(BlockingRepository(nativeBridge)),
      permissionsController: PermissionsController(
        PermissionsRepository(nativeBridge),
      ),
      schedulesController: SchedulesController(
        SchedulesRepository(nativeBridge),
      ),
      detectedGamesController: DetectedGamesController(
        installedApps,
        gameCatalog,
      ),
      installedAppsRepository: installedApps,
      gameCatalogRepository: gameCatalog,
      premiumController: PremiumController(
        subscriptions: subscriptions ?? RevenueCatSubscriptionService(),
        auth: auth ?? FirebaseAuthService(),
        trials: trials ?? FirestoreTrialService(),
        bridge: nativeBridge,
        unlockWithoutKeys: unlockWithoutKeys,
      ),
    );
  }

  final BlockingController blockingController;
  final PermissionsController permissionsController;
  final SchedulesController schedulesController;
  final DetectedGamesController detectedGamesController;
  final InstalledAppsRepository installedAppsRepository;
  final GameCatalogRepository gameCatalogRepository;

  /// Premium and the parent's account.
  final PremiumController premiumController;
}
