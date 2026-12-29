const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// 2:05 pm
String clockText(DateTime at) =>
    '${at.hour % 12 == 0 ? 12 : at.hour % 12}:'
    '${at.minute.toString().padLeft(2, '0')} ${at.hour < 12 ? 'am' : 'pm'}';

/// 5 Jan 2027
String dateText(DateTime at) => '${at.day} ${_months[at.month - 1]} ${at.year}';

/// Today, Tomorrow, or in 9 days. Counts calendar days, not 24-hour blocks.
String daysAwayText(DateTime at, {DateTime? now}) {
  final from = now ?? DateTime.now();
  final days = DateTime.utc(at.year, at.month, at.day)
      .difference(DateTime.utc(from.year, from.month, from.day))
      .inDays;
  return switch (days) { 0 => 'Today', 1 => 'Tomorrow', _ => 'in $days days' };
}

/// 14:05 becomes 2:05 pm.
String reminderTimeText(String time) {
  final parts = time.split(':').map(int.parse).toList();
  return clockText(DateTime(2000, 1, 1, parts[0], parts[1]));
}
