/// What the native blocker enforces, plus block statistics for testing.
class BlockingConfig {
  const BlockingConfig({
    required this.protectionEnabled,
    required this.blockedPackages,
    required this.blockedAppCount,
    required this.strictModeEnabled,
    required this.blockCount,
    this.scheduledAppCount = 0,
    this.onboardingCompleted = false,
    this.allowedGameSuggestions = const {},
    this.pinOwnerEmail,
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

  /// The first-launch introduction and setup guide were finished or skipped.
  final bool onboardingCompleted;

  /// Android: found games the parent chose to allow, so Home stops suggesting
  /// them.
  final Set<String> allowedGameSuggestions;

  /// The parent account (email) that set the PIN (lower case). A forgotten PIN
  /// is reset with its password. Null for PINs from older versions.
  final String? pinOwnerEmail;

  /// How many times the native service has blocked an app (all time).
  final int blockCount;
  final String? lastBlockedPackage;
  final DateTime? lastBlockedAt;

  factory BlockingConfig.fromMap(Map<String, Object?> map) {
    final lastBlockedAtMillis = (map['lastBlockedAtMillis'] as int?) ?? 0;
    final blockedPackages = {
      ...((map['blockedPackages'] as List<Object?>?) ?? const [])
          .cast<String>(),
    };
    return BlockingConfig(
      protectionEnabled: map['protectionEnabled'] as bool? ?? false,
      blockedPackages: blockedPackages,
      blockedAppCount: map['blockedAppCount'] as int? ?? blockedPackages.length,
      scheduledAppCount: map['scheduledAppCount'] as int? ?? 0,
      onboardingCompleted: map['onboardingCompleted'] as bool? ?? false,
      allowedGameSuggestions: {
        ...((map['allowedGameSuggestions'] as List<Object?>?) ?? const [])
            .cast<String>(),
      },
      strictModeEnabled: map['strictModeEnabled'] as bool? ?? false,
      blockCount: map['blockCount'] as int? ?? 0,
      pinOwnerEmail: map['pinOwnerEmail'] as String?,
      lastBlockedPackage: map['lastBlockedPackage'] as String?,
      lastBlockedAt: lastBlockedAtMillis > 0
          ? DateTime.fromMillisecondsSinceEpoch(lastBlockedAtMillis)
          : null,
    );
  }
}
