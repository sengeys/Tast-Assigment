import 'template_schedule.dart';

enum AssignmentTimelineStatus { preparing, nearTime, inProgress, completed }

AssignmentTimelineStatus assignmentTimelineStatus(
  Map<String, dynamic> assignment, {
  required DateTime now,
}) {
  if (assignment['schedule_sessions'] is List) {
    final sessions = templateSessionsFromRecord(assignment);
    if (sessions.length > 1) {
      DateTime at(TemplateSession session, bool start) {
        final time = start ? session.start : session.end;
        return DateTime(
          session.date.year,
          session.date.month,
          session.date.day,
          time.hour,
          time.minute,
        );
      }

      if (sessions.any(
        (session) =>
            !now.isBefore(at(session, true)) &&
            !now.isAfter(at(session, false)),
      )) {
        return AssignmentTimelineStatus.inProgress;
      }
      final upcoming =
          sessions
              .map((session) => at(session, true))
              .where((date) => date.isAfter(now))
              .toList()
            ..sort();
      if (upcoming.isEmpty) return AssignmentTimelineStatus.completed;
      return upcoming.first.difference(now) <= const Duration(hours: 1)
          ? AssignmentTimelineStatus.nearTime
          : AssignmentTimelineStatus.preparing;
    }
  }
  final date = DateTime.tryParse((assignment['task_date'] ?? '').toString());
  if (date == null) return AssignmentTimelineStatus.completed;

  final day = DateTime(date.year, date.month, date.day);
  final endMinute = assignment['end_min'];
  final end = endMinute is int
      ? day.add(Duration(minutes: endMinute))
      : DateTime(day.year, day.month, day.day, 23, 59, 59);
  if (now.isAfter(end)) return AssignmentTimelineStatus.completed;

  final startMinute = assignment['start_min'];
  if (startMinute is! int) {
    return now.isBefore(day)
        ? AssignmentTimelineStatus.preparing
        : AssignmentTimelineStatus.inProgress;
  }
  final start = day.add(Duration(minutes: startMinute));
  if (!now.isBefore(start)) return AssignmentTimelineStatus.inProgress;
  return start.difference(now) <= const Duration(hours: 1)
      ? AssignmentTimelineStatus.nearTime
      : AssignmentTimelineStatus.preparing;
}
