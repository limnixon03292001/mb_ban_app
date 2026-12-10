import '../../../core/platform/native_bridge.dart';
import '../domain/permission_status.dart';

class PermissionsRepository {
  const PermissionsRepository(this._bridge);

  final NativeBridge _bridge;

  Future<PermissionStatus> getStatus() async =>
      PermissionStatus.fromMap(await _bridge.invokeMap('getPermissionStatus'));

  /// iOS only: shows Apple's Screen Time prompt; a parent approves with their
  /// Apple Account. Fails with a readable message if this isn't a child account.
  Future<PermissionStatus> requestScreenTimeAccess() async =>
      PermissionStatus.fromMap(
        await _bridge.invokeMap('requestScreenTimeAccess'),
      );

  Future<void> openAccessibilitySettings() =>
      _bridge.invokeVoid('openAccessibilitySettings');

  Future<void> openAppDetailsSettings() =>
      _bridge.invokeVoid('openAppDetailsSettings');

  /// Android only: Settings > Usage access (for daily time limits).
  /// Android only: the system's "Allow notifications?" dialog, or the app's
  /// notification settings once Android no longer shows it.
  Future<void> requestNotifications() =>
      _bridge.invokeVoid('requestNotifications');

  Future<void> openUsageAccessSettings() =>
      _bridge.invokeVoid('openUsageAccessSettings');
}
