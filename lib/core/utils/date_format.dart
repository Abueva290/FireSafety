// Simple date/time text without extra packages.
// formatDate(...)     -> "Mon, Nov 24, 2026"
// formatTime(...)     -> "2:05 PM"
// formatDateTime(...) -> "Mon, Nov 24, 2026, 2:05 PM"

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String formatDate(DateTime d) =>
    '${_days[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}, ${d.year}';

String formatTime(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
}

String formatDateTime(DateTime d) => '${formatDate(d)}, ${formatTime(d)}';

/// "just now", "5 min ago", "3 h ago", or the date for older times.
String timeAgo(DateTime time, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return formatDate(time);
}

/// Same day N months later. Dart rolls over extra months/days by itself,
/// e.g. Jan 31 + 1 month -> Mar 3 (Feb has fewer days).
DateTime addMonths(DateTime d, int months) =>
    DateTime(d.year, d.month + months, d.day, d.hour, d.minute);

/// Whole days from today until [d] (negative = already passed).
int daysUntil(DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final a = DateTime(today.year, today.month, today.day);
  final b = DateTime(d.year, d.month, d.day);
  return b.difference(a).inDays;
}
