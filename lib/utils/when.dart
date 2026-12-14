/// "Just now", "2 min ago", "Today, 8:15", "Yesterday", "Fri, 11 Dec",
/// "11 Dec 2025".
String whenOpened(DateTime at, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = n.difference(at);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  String two(int v) => v.toString().padLeft(2, '0');
  if (days == 0) return 'Today, ${at.hour}:${two(at.minute)}';
  if (days == 1) return 'Yesterday';
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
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
  if (days < 7) {
    return '${weekdays[at.weekday - 1]}, ${at.day} ${months[at.month - 1]}';
  }
  if (at.year == n.year) return '${at.day} ${months[at.month - 1]}';
  return '${at.day} ${months[at.month - 1]} ${at.year}';
}
