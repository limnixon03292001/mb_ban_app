import '../../../core/platform/native_bridge.dart';
import '../domain/app_rule.dart';
import '../domain/managed_app.dart';

/// Schedules and daily time limits of the selected apps (Android only).
class SchedulesRepository {
  const SchedulesRepository(this._bridge);

  final NativeBridge _bridge;

  /// Slow-ish: loads icons and today's usage. The native side runs it off the
  /// main thread.
  Future<SchedulesOverview> getOverview() async =>
      SchedulesOverview.fromMap(await _bridge.invokeMap('getAppRules'));

  /// Rejected natively while Strict mode is on.
  Future<void> setRule(String packageName, AppRule rule) => _bridge.invokeVoid(
    'setAppRule',
    {'packageName': packageName, 'rule': rule.toMap()},
  );
}
