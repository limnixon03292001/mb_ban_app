const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "13 Dec", or "13 Dec 2027" when it isn't this year (or [withYear]).
String formatDate(DateTime date, {bool withYear = false, DateTime? now}) {
  final day = '${date.day} ${_months[date.month - 1]}';
  final thisYear = (now ?? DateTime.now()).year;
  return withYear || date.year != thisYear ? '$day ${date.year}' : day;
}
