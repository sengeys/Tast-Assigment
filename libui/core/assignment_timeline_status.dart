import 'template_schedule.dart';

enum AssignmentTimelineStatus {
  preparing,
  nearTime,
  inProgress,
  completed,
}

const assignmentNearTimeWindow = Duration(hours: 1);

AssignmentTimelineStatus assignmentTimelineStatus(
  Map<String, dynamic> assignment, {
  required DateTime now,
}) {
  if (assignment['schedule_sessions'] is List) {
    final sessions = templateSessionsFromRecord(assignment);
    if (sessions.length > 1) {
      final orderedSessions = [...sessions]..sort((left, right) {
          final leftAt = DateTime(
            left.date.year,
            left.date.month,
            left.date.day,
            left.start.hour,
            left.start.minute,
          );
          final rightAt = DateTime(
            right.date.year,
            right.date.month,
            right.date.day,
            right.start.hour,
            right.start.minute,
          );
          return leftAt.compareTo(rightAt);
        });
      for (final session in orderedSessions) {
        final startAt = DateTime(
          session.date.year,
          session.date.month,
          session.date.day,
          session.start.hour,
          session.start.minute,
        );
        final endAt = DateTime(
          session.date.year,
          session.date.month,
          session.date.day,
          session.end.hour,
          session.end.minute,
        );
        if (!now.isBefore(startAt) && !now.isAfter(endAt)) {
          return AssignmentTimelineStatus.inProgress;
        }
      }

      final upcomingSessions = orderedSessions.where((session) {
        final startAt = DateTime(
          session.date.year,
          session.date.month,
          session.date.day,
          session.start.hour,
          session.start.minute,
        );
        return startAt.isAfter(now);
      }).toList();
      if (upcomingSessions.isEmpty) return AssignmentTimelineStatus.completed;
      final upcomingSession = upcomingSessions.first;
      final startAt = DateTime(
        upcomingSession.date.year,
        upcomingSession.date.month,
        upcomingSession.date.day,
        upcomingSession.start.hour,
        upcomingSession.start.minute,
      );
      return startAt.difference(now) <= assignmentNearTimeWindow
          ? AssignmentTimelineStatus.nearTime
          : AssignmentTimelineStatus.preparing;
    }
  }

  final parsedDate = DateTime.tryParse(
    (assignment['task_date'] ?? '').toString(),
  );
  if (parsedDate == null) return AssignmentTimelineStatus.completed;

  final eventDay = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
  final endMinute = assignment['end_min'];
  final endAt = endMinute is int
      ? eventDay.add(Duration(minutes: endMinute))
      : DateTime(
          eventDay.year,
          eventDay.month,
          eventDay.day,
          23,
          59,
          59,
        );
  if (now.isAfter(endAt)) return AssignmentTimelineStatus.completed;

  final startMinute = assignment['start_min'];
  if (startMinute is! int) {
    return now.isBefore(eventDay)
        ? AssignmentTimelineStatus.preparing
        : AssignmentTimelineStatus.inProgress;
  }

  final startAt = eventDay.add(Duration(minutes: startMinute));
  if (!now.isBefore(startAt)) return AssignmentTimelineStatus.inProgress;
  if (startAt.difference(now) <= assignmentNearTimeWindow) {
    return AssignmentTimelineStatus.nearTime;
  }
  return AssignmentTimelineStatus.preparing;
}
