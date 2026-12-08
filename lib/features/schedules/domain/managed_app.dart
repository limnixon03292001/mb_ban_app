import 'dart:typed_data';

import 'app_rule.dart';

/// A selected app with its rule and today's screen time.
class ManagedApp {
  const ManagedApp({
    required this.packageName,
    required this.label,
    required this.rule,
    this.icon,
    this.usedToday,
  });

  final String packageName;
  final String label;
  final AppRule rule;

  /// PNG bytes; null when the app was uninstalled meanwhile.
  final Uint8List? icon;

  /// Null when it can't be measured (no Usage access).
  final Duration? usedToday;

  ManagedApp withRule(AppRule rule) => ManagedApp(
    packageName: packageName,
    label: label,
    rule: rule,
    icon: icon,
    usedToday: usedToday,
  );

  factory ManagedApp.fromMap(Map<Object?, Object?> map) {
    final usedMillis = map['usedTodayMillis'] as int?;
    return ManagedApp(
      packageName: map['packageName'] as String,
      label: map['label'] as String,
      rule: AppRule.fromMap(map['rule'] as Map<Object?, Object?>),
      icon: map['icon'] as Uint8List?,
      usedToday: usedMillis == null ? null : Duration(milliseconds: usedMillis),
    );
  }
}

/// Everything the schedules screen shows.
class SchedulesOverview {
  const SchedulesOverview({
    required this.usageAccessGranted,
    required this.apps,
  });

  final bool usageAccessGranted;
  final List<ManagedApp> apps;

  factory SchedulesOverview.fromMap(Map<String, Object?> map) =>
      SchedulesOverview(
        usageAccessGranted: map['usageAccessGranted'] as bool? ?? false,
        apps: [
          for (final app in (map['apps'] as List<Object?>? ?? const []))
            ManagedApp.fromMap(app as Map<Object?, Object?>),
        ],
      );
}
