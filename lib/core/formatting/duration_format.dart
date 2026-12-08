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

/// "18:05" (24-hour clock, like the blocked screen).
String formatClock(int minuteOfDay) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(minuteOfDay ~/ 60)}:${two(minuteOfDay % 60)}';
}
