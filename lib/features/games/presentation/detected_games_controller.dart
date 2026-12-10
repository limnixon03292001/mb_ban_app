import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../installed_apps/data/installed_apps_repository.dart';
import '../../installed_apps/domain/installed_app.dart';
import '../data/game_catalog_repository.dart';

/// Games found on this device (Android), for the Home screen's "Games
/// detected" count and "not blocked yet" suggestion.
class DetectedGamesController extends ChangeNotifier {
  DetectedGamesController(this._appsRepository, this._catalogRepository);

  final InstalledAppsRepository _appsRepository;
  final GameCatalogRepository _catalogRepository;

  List<InstalledApp>? _games;

  /// Null until loaded (or if the app list can't be read).
  List<InstalledApp>? get games => _games;

  /// Uses the last app list unless [refresh] is set (e.g. after "Find games").
  Future<void> load({bool refresh = false}) async {
    try {
      final catalog = await _catalogRepository.load();
      final apps = await _appsRepository.getLaunchableApps(refresh: refresh);
      _games = [
        for (final app in apps)
          if (catalog.sourceOf(
                app.packageName,
                declaresGame: app.declaresGame,
              ) !=
              null)
            app,
      ];
    } on AppException {
      // The count is a nice-to-have on Home; Find games shows the error.
      _games = null;
    }
    notifyListeners();
  }

  /// Detected games that are not blocked.
  List<InstalledApp> notBlocked(Set<String> blockedPackages) => [
    for (final game in _games ?? const <InstalledApp>[])
      if (!blockedPackages.contains(game.packageName)) game,
  ];
}
