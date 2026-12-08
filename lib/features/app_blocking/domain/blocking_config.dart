/// What the native blocker enforces, plus block statistics for testing.
class BlockingConfig {
  const BlockingConfig({
    required this.protectionEnabled,
    required this.blockedPackages,
    required this.blockCount,
    this.lastBlockedPackage,
    this.lastBlockedAt,
  });

  static const empty = BlockingConfig(
    protectionEnabled: false,
    blockedPackages: {},
    blockCount: 0,
  );

  final bool protectionEnabled;
  final Set<String> blockedPackages;

  /// How many times the native service has blocked an app (all time).
  final int blockCount;
  final String? lastBlockedPackage;
  final DateTime? lastBlockedAt;

  factory BlockingConfig.fromMap(Map<String, Object?> map) {
    final lastBlockedAtMillis = (map['lastBlockedAtMillis'] as int?) ?? 0;
    return BlockingConfig(
      protectionEnabled: map['protectionEnabled'] as bool? ?? false,
      blockedPackages: {
        ...((map['blockedPackages'] as List<Object?>?) ?? const [])
            .cast<String>(),
      },
      blockCount: map['blockCount'] as int? ?? 0,
      lastBlockedPackage: map['lastBlockedPackage'] as String?,
      lastBlockedAt: lastBlockedAtMillis > 0
          ? DateTime.fromMillisecondsSinceEpoch(lastBlockedAtMillis)
          : null,
    );
  }
}
