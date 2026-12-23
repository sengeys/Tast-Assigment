String formatRelativeTime(DateTime createdAt, DateTime now) {
  createdAt = now.isUtc ? createdAt.toUtc() : createdAt.toLocal();
  final seconds = now.difference(createdAt).inSeconds;
  if (seconds < 60) return '${seconds < 0 ? 0 : seconds}s ago';
  if (seconds < 3600) return '${seconds ~/ 60}m ago';
  if (seconds < 86400) return '${seconds ~/ 3600}h ago';
  if (seconds < 604800) return '${seconds ~/ 86400}d ago';

  var months = (now.year - createdAt.year) * 12 + now.month - createdAt.month;
  final lastDay = DateTime.utc(now.year, now.month + 1, 0).day;
  final anniversaryDay = createdAt.day > lastDay ? lastDay : createdAt.day;
  final anniversary = DateTime.utc(
    now.year,
    now.month,
    anniversaryDay,
    createdAt.hour,
    createdAt.minute,
    createdAt.second,
    createdAt.millisecond,
    createdAt.microsecond,
  );
  final current = DateTime.utc(
    now.year,
    now.month,
    now.day,
    now.hour,
    now.minute,
    now.second,
    now.millisecond,
    now.microsecond,
  );
  if (current.isBefore(anniversary)) months--;

  if (months >= 12) return '${months ~/ 12}y ago';
  if (months >= 1) return '${months}mo ago';
  return '${seconds ~/ 604800}w ago';
}
