import '../../../core/platform/native_bridge.dart';
import '../domain/installed_app.dart';

class InstalledAppsRepository {
  const InstalledAppsRepository(this._bridge);

  final NativeBridge _bridge;

  /// Launchable apps: user-installed apps first, then preinstalled ones, A–Z.
  Future<List<InstalledApp>> getLaunchableApps() async {
    final raw = await _bridge.invokeList('getInstalledApps');
    final apps = raw
        .map((item) => InstalledApp.fromMap(item! as Map<Object?, Object?>))
        .toList();
    apps.sort((a, b) {
      if (a.isSystemApp != b.isSystemApp) return a.isSystemApp ? 1 : -1;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    return apps;
  }
}
