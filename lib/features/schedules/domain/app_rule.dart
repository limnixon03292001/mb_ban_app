import '../../../core/formatting/duration_format.dart';

/// When a selected app may be used (Android). Enforced natively; this class
/// only edits and describes it.
///
/// Days are [DateTime.weekday] numbers (1 = Monday ... 7 = Sunday). The allowed
/// hours are [startMinute] to [endMinute] (minutes after midnight); both null
/// means all day.
class AppRule {
  const AppRule({
    required this.allowedDays,
    this.startMinute,
    this.endMinute,
    this.dailyLimits = const {},
  });

  /// No allowed day: blocked all the time.
  static const alwaysBlocked = AppRule(allowedDays: {});

  /// Starting point when a parent switches an app to "Allowed at set times".
  static const defaultAllowed = AppRule(
    allowedDays: {1, 2, 3, 4, 5, 6, 7},
    dailyLimits: {1: 60, 2: 60, 3: 60, 4: 60, 5: 60, 6: 60, 7: 60},
  );

  static const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final Set<int> allowedDays;
  final int? startMinute;
  final int? endMinute;

  /// Maximum minutes of use per weekday (needs Usage access). A day without an
  /// entry has no limit.
  final Map<int, int> dailyLimits;

  bool get isAlwaysBlocked => allowedDays.isEmpty;
  bool get isAllDay => startMinute == null;

  /// Minutes allowed on [weekday], or null for no limit.
  int? limitFor(int weekday) => dailyLimits[weekday];

  /// Why this rule can't be saved, or null when it is fine.
  String? get validationError {
    if (isAlwaysBlocked) return null;
    final start = startMinute, end = endMinute;
    if (start != null && end != null && start >= end) {
      return 'The end time must be after the start time.';
    }
    return null;
  }

  /// "Always blocked", "Allowed Mon–Fri, 15:00–17:00 · max 1 h a day",
  /// "Allowed every day · max 1 h Mon–Fri; 3 h weekends".
  String get summary {
    if (isAlwaysBlocked) return 'Always blocked';
    final start = startMinute, end = endMinute;
    final hours = start == null || end == null
        ? ''
        : ', ${formatClock(start)}–${formatClock(end)}';
    return 'Allowed ${describeDays(allowedDays)}$hours${_describeLimits()}';
  }

  String _describeLimits() {
    // Allowed days grouped by their limit, in weekday order.
    final groups = <int?, List<int>>{};
    for (final day in allowedDays.toList()..sort()) {
      groups.putIfAbsent(dailyLimits[day], () => []).add(day);
    }
    if (groups.length == 1) {
      final limit = groups.keys.single;
      return limit == null ? '' : ' · max ${formatMinutes(limit)} a day';
    }
    final parts = [
      for (final MapEntry(key: limit, value: days) in groups.entries)
        '${limit == null ? 'no limit' : formatMinutes(limit)} '
            '${describeDays(days.toSet())}',
    ];
    return ' · max ${parts.join('; ')}';
  }

  /// "every day", "Mon–Fri", "weekends", "Mon, Wed".
  static String describeDays(Set<int> daySet) {
    final days = daySet.toList()..sort();
    if (days.length == 7) return 'every day';
    if (_sameDays(days, const [1, 2, 3, 4, 5])) return 'Mon–Fri';
    if (_sameDays(days, const [6, 7])) return 'weekends';
    return days.map((day) => dayNames[day - 1]).join(', ');
  }

  static bool _sameDays(List<int> a, List<int> b) =>
      a.length == b.length && a.every(b.contains);

  factory AppRule.fromMap(Map<Object?, Object?> map) => AppRule(
    allowedDays: {
      ...((map['allowedDays'] as List<Object?>?) ?? const []).cast<int>(),
    },
    startMinute: map['startMinute'] as int?,
    endMinute: map['endMinute'] as int?,
    dailyLimits: {
      for (final MapEntry(:key, :value)
          in ((map['dailyLimits'] as Map<Object?, Object?>?) ?? const {})
              .entries)
        key as int: value as int,
    },
  );

  Map<String, Object?> toMap() => {
    'allowedDays': allowedDays.toList()..sort(),
    'startMinute': startMinute,
    'endMinute': endMinute,
    // Only allowed days: a limit on a blocked day means nothing.
    'dailyLimits': {
      for (final day in allowedDays.toList()..sort()) day: ?dailyLimits[day],
    },
  };
}
