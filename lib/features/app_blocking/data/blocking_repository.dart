import '../../../core/platform/native_bridge.dart';
import '../domain/blocking_config.dart';

/// Reads and writes the blocking config, which is persisted natively so the
/// accessibility service can use it while the Flutter UI is closed.
class BlockingRepository {
  const BlockingRepository(this._bridge);

  final NativeBridge _bridge;

  Future<BlockingConfig> getConfig() async =>
      BlockingConfig.fromMap(await _bridge.invokeMap('getBlockingConfig'));

  Future<BlockingConfig> setProtectionEnabled(bool enabled) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('setProtectionEnabled', {'enabled': enabled}),
      );

  /// iOS only: opens Apple's app picker and saves the choice (or keeps the old
  /// one on Cancel).
  Future<BlockingConfig> pickApps() async =>
      BlockingConfig.fromMap(await _bridge.invokeMap('pickApps'));

  /// Stores [pin] as the new parent PIN and turns on Strict mode and protection.
  Future<BlockingConfig> enableStrictMode(String pin) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('enableStrictMode', {'pin': pin}),
      );

  /// Fails with an AppException for a wrong PIN or during the lockout period.
  Future<BlockingConfig> disableStrictMode(String pin) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('disableStrictMode', {'pin': pin}),
      );

  /// Forgotten PIN, step 1: the phone's screen lock is confirmed, then the
  /// waiting period starts.
  Future<BlockingConfig> requestPinRecovery() async =>
      BlockingConfig.fromMap(await _bridge.invokeMap('requestPinRecovery'));

  Future<BlockingConfig> cancelPinRecovery() async =>
      BlockingConfig.fromMap(await _bridge.invokeMap('cancelPinRecovery'));

  /// Forgotten PIN, step 2 (after the wait): screen lock again, Strict mode off.
  Future<BlockingConfig> completePinRecovery() async =>
      BlockingConfig.fromMap(await _bridge.invokeMap('completePinRecovery'));

  Future<void> openScreenLockSettings() =>
      _bridge.invokeVoid('openScreenLockSettings');

  Future<BlockingConfig> setBlockedPackages(Set<String> packages) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('setBlockedPackages', {
          'packages': packages.toList(),
        }),
      );
}
