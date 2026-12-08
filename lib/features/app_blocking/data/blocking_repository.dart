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

  Future<BlockingConfig> setBlockedPackages(Set<String> packages) async =>
      BlockingConfig.fromMap(
        await _bridge.invokeMap('setBlockedPackages', {
          'packages': packages.toList(),
        }),
      );
}
