import '../../../core/platform/native_bridge.dart';
import '../domain/permission_status.dart';

class PermissionsRepository {
  const PermissionsRepository(this._bridge);

  final NativeBridge _bridge;

  Future<PermissionStatus> getStatus() async =>
      PermissionStatus.fromMap(await _bridge.invokeMap('getPermissionStatus'));

  Future<void> openAccessibilitySettings() =>
      _bridge.invokeVoid('openAccessibilitySettings');

  Future<void> openAppDetailsSettings() =>
      _bridge.invokeVoid('openAppDetailsSettings');
}
