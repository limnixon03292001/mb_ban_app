/// "23 h 5 min", "12 min", "1 min" for countdowns: rounded up, so a countdown
/// never shows "0 min" before it has really finished.
String formatDuration(Duration duration) {
  final totalMinutes = (duration.inSeconds / 60).ceil().clamp(1, 1 << 31);
  return formatMinutes(totalMinutes);
}

/// "1 h 30 min", "2 h", "45 min", "0 min".
String formatMinutes(int totalMinutes) {
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '$hours h';
  return '$hours h $minutes min';
}

/// "6:05 PM", "12:00 AM": a 12-hour clock, the easiest for most parents to
/// read. Same format as the native block screen and warnings (ClockFormat.kt).
/// The end of the day (minute 1440) is midnight, "12:00 AM".
String formatClock(int minuteOfDay) {
  final hour24 = (minuteOfDay ~/ 60) % 24;
  final minute = (minuteOfDay % 60).toString().padLeft(2, '0');
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:$minute ${hour24 < 12 ? 'AM' : 'PM'}';
}

/// The time of day of [time], as [formatClock] writes it.
String formatTimeOf(DateTime time) => formatClock(time.hour * 60 + time.minute);

/// "2 days 5 h", "5 h 20 min", "12 min", "less than a minute": time left,
/// rounded down, at most two parts.
String formatTimeLeft(Duration left) {
  if (left.inMinutes < 1) return 'less than a minute';
  final days = left.inDays;
  final hours = left.inHours % 24;
  final minutes = left.inMinutes % 60;
  if (days > 0) {
    final dayText = days == 1 ? '1 day' : '$days days';
    return hours == 0 ? dayText : '$dayText $hours h';
  }
  if (hours > 0) return minutes == 0 ? '$hours h' : '$hours h $minutes min';
  return '$minutes min';
}
