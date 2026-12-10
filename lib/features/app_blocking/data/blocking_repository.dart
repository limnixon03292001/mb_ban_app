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
  /// [ownerEmail] (Android: required) is the parent account whose password
  /// resets a forgotten PIN.
  Future<BlockingConfig> enableStrictMode(
    String pin, {
    String? ownerEmail,
  }) async => BlockingConfig.fromMap(
    await _bridge.invokeMap('enableStrictMode', {
      'pin': pin,
      'ownerEmail': ownerEmail,
    }),
  );

  /// The parent PIN for another protected action (signing out, deleting the
  /// account). Strict mode stays on. Fails with an AppException for a wrong
  /// PIN or during the lockout period.
  Future<BlockingConfig> verifyParentPin(String pin) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('verifyParentPin', {'pin': pin}),
      );

  /// A forgotten PIN, after the account password was confirmed: a new PIN,
  /// Strict mode stays on.
  Future<BlockingConfig> resetParentPin(String pin) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('resetParentPin', {'pin': pin}),
      );

  /// Fails with an AppException for a wrong PIN or during the lockout period.
  Future<BlockingConfig> disableStrictMode(String pin) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('disableStrictMode', {'pin': pin}),
      );

  Future<BlockingConfig> setOnboardingCompleted(bool completed) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('setOnboardingCompleted', {
          'completed': completed,
        }),
      );

  /// "Allow it" on a found game: Home stops suggesting it. Nothing is unblocked.
  Future<BlockingConfig> allowGameSuggestion(String packageName) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('allowGameSuggestion', {
          'packageName': packageName,
        }),
      );

  Future<BlockingConfig> setBlockedPackages(Set<String> packages) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('setBlockedPackages', {
          'packages': packages.toList(),
        }),
      );
}
