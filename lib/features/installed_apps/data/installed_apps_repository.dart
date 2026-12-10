import '../../../core/platform/native_bridge.dart';
import '../domain/installed_app.dart';

class InstalledAppsRepository {
  InstalledAppsRepository(this._bridge);

  final NativeBridge _bridge;
  List<InstalledApp>? _cached;

  /// Launchable apps: user-installed apps first, then preinstalled ones, A–Z.
  /// Slow (icons), so the last result is reused unless [refresh] is set.
  Future<List<InstalledApp>> getLaunchableApps({bool refresh = false}) async {
    final cached = _cached;
    if (cached != null && !refresh) return cached;
    final raw = await _bridge.invokeList('getInstalledApps');
    final apps = raw
        .map((item) => InstalledApp.fromMap(item! as Map<Object?, Object?>))
        .toList();
    apps.sort((a, b) {
      if (a.isSystemApp != b.isSystemApp) return a.isSystemApp ? 1 : -1;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    return _cached = apps;
  }
}
