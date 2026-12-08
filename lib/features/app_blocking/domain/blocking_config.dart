/// What the native blocker enforces, plus block statistics for testing.
class BlockingConfig {
  const BlockingConfig({
    required this.protectionEnabled,
    required this.blockedPackages,
    required this.blockedAppCount,
    required this.strictModeEnabled,
    required this.blockCount,
    this.scheduledAppCount = 0,
    this.deviceSecure = true,
    this.pinRecoveryAvailableAt,
    this.pinRecoveryDelay = const Duration(hours: 24),
    this.lastBlockedPackage,
    this.lastBlockedAt,
  });

  static const empty = BlockingConfig(
    protectionEnabled: false,
    blockedPackages: {},
    blockedAppCount: 0,
    strictModeEnabled: false,
    blockCount: 0,
  );

  final bool protectionEnabled;

  /// Android package names. Always empty on iOS, where Apple's picker returns
  /// opaque tokens that never reveal which apps were chosen.
  final Set<String> blockedPackages;

  /// How many items are blocked. On iOS this counts apps, categories and websites.
  final int blockedAppCount;

  /// Android: selected apps that are allowed at set times (schedule or daily
  /// limit) instead of always blocked.
  final int scheduledAppCount;

  /// Settings/uninstall are blocked and our controls are locked behind the parent PIN.
  final bool strictModeEnabled;

  /// Android: the phone has a screen lock. Strict mode requires one, because
  /// it is how a forgotten parent PIN is recovered. (Not reported on iOS.)
  final bool deviceSecure;

  /// When a requested PIN reset becomes available; null if none was requested.
  final DateTime? pinRecoveryAvailableAt;

  /// Waiting time before a requested reset is possible (24 h).
  final Duration pinRecoveryDelay;

  /// How many times the native service has blocked an app (all time).
  final int blockCount;
  final String? lastBlockedPackage;
  final DateTime? lastBlockedAt;

  factory BlockingConfig.fromMap(Map<String, Object?> map) {
    final lastBlockedAtMillis = (map['lastBlockedAtMillis'] as int?) ?? 0;
    final recoveryAtMillis = (map['pinRecoveryAvailableAtMillis'] as int?) ?? 0;
    final blockedPackages = {
      ...((map['blockedPackages'] as List<Object?>?) ?? const [])
          .cast<String>(),
    };
    return BlockingConfig(
      protectionEnabled: map['protectionEnabled'] as bool? ?? false,
      blockedPackages: blockedPackages,
      blockedAppCount: map['blockedAppCount'] as int? ?? blockedPackages.length,
      scheduledAppCount: map['scheduledAppCount'] as int? ?? 0,
      strictModeEnabled: map['strictModeEnabled'] as bool? ?? false,
      blockCount: map['blockCount'] as int? ?? 0,
      deviceSecure: map['deviceSecure'] as bool? ?? true,
      pinRecoveryAvailableAt: recoveryAtMillis > 0
          ? DateTime.fromMillisecondsSinceEpoch(recoveryAtMillis)
          : null,
      pinRecoveryDelay: Duration(
        milliseconds:
            map['pinRecoveryDelayMillis'] as int? ??
            const Duration(hours: 24).inMilliseconds,
      ),
      lastBlockedPackage: map['lastBlockedPackage'] as String?,
      lastBlockedAt: lastBlockedAtMillis > 0
          ? DateTime.fromMillisecondsSinceEpoch(lastBlockedAtMillis)
          : null,
    );
  }
}
