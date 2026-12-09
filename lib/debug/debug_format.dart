String _two(int value) => value.toString().padLeft(2, '0');

/// Local time as `yyyy-MM-dd HH:mm:ss`; `—` for null. Not localized: the
/// drawer is English-only (docs/debug-drawer.md).
String formatDebugTime(DateTime? time) {
  if (time == null) return '—';
  final t = time.toLocal();
  return '${t.year}-${_two(t.month)}-${_two(t.day)} '
      '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
}

/// `in 1h 2m`, `in 40s`, or `expired 3m ago`: the two largest units.
String formatDebugRemaining(DateTime expiresAt, DateTime now) {
  final diff = expiresAt.difference(now);
  final text = _span(diff.abs());
  return diff.isNegative ? 'expired $text ago' : 'in $text';
}

String _span(Duration d) {
  final parts = <String>[
    if (d.inDays > 0) '${d.inDays}d',
    if (d.inHours % 24 > 0) '${d.inHours % 24}h',
    if (d.inMinutes % 60 > 0) '${d.inMinutes % 60}m',
    if (d.inSeconds % 60 > 0) '${d.inSeconds % 60}s',
  ];
  return parts.isEmpty ? '0s' : parts.take(2).join(' ');
}
