const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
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

/// "Fri, 4 Dec 2026"
String formatDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';

/// "09:05"
String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today", "Yesterday" or the full date.
String friendlyDate(DateTime d) {
  final now = DateTime.now();
  if (isSameDay(d, now)) return 'Today';
  if (isSameDay(d, now.subtract(const Duration(days: 1)))) return 'Yesterday';
  return formatDate(d);
}

String newId() => DateTime.now().microsecondsSinceEpoch.toString();
