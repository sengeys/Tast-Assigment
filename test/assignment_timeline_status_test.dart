import 'package:flutter_test/flutter_test.dart';
import 'package:task_assignment/core/assignment_timeline_status.dart';

void main() {
  final assignment = {
    'task_date': '2026-12-22',
    'start_min': 600,
    'end_min': 660,
  };

  test('classifies the boundaries of a scheduled assignment', () {
    expect(
      assignmentTimelineStatus(assignment, now: DateTime(2026, 12, 22, 8, 59)),
      AssignmentTimelineStatus.preparing,
    );
    expect(
      assignmentTimelineStatus(assignment, now: DateTime(2026, 12, 22, 9)),
      AssignmentTimelineStatus.nearTime,
    );
    expect(
      assignmentTimelineStatus(assignment, now: DateTime(2026, 12, 22, 10)),
      AssignmentTimelineStatus.inProgress,
    );
    expect(
      assignmentTimelineStatus(assignment, now: DateTime(2026, 12, 22, 11)),
      AssignmentTimelineStatus.inProgress,
    );
    expect(
      assignmentTimelineStatus(assignment, now: DateTime(2026, 12, 22, 11, 1)),
      AssignmentTimelineStatus.completed,
    );
  });

  test('assignments without times last through the event day', () {
    final noTimes = {'task_date': '2026-12-22'};
    expect(
      assignmentTimelineStatus(noTimes, now: DateTime(2026, 12, 21)),
      AssignmentTimelineStatus.preparing,
    );
    expect(
      assignmentTimelineStatus(noTimes, now: DateTime(2026, 12, 22, 12)),
      AssignmentTimelineStatus.inProgress,
    );
    expect(
      assignmentTimelineStatus(noTimes, now: DateTime(2026, 12, 23)),
      AssignmentTimelineStatus.completed,
    );
  });

  test('tracks later sessions after the first has ended', () {
    final multiple = {
      ...assignment,
      'schedule_sessions': [
        {'date': '2026-12-22', 'start_time': '10:00', 'end_time': '11:00'},
        {'date': '2026-12-23', 'start_time': '15:00', 'end_time': '16:00'},
      ],
    };
    expect(assignmentTimelineStatus(multiple, now: DateTime(2026, 12, 22, 12)),
        AssignmentTimelineStatus.preparing);
    expect(assignmentTimelineStatus(multiple, now: DateTime(2026, 12, 23, 14)),
        AssignmentTimelineStatus.nearTime);
    expect(assignmentTimelineStatus(multiple, now: DateTime(2026, 12, 23, 15)),
        AssignmentTimelineStatus.inProgress);
    expect(assignmentTimelineStatus(multiple, now: DateTime(2026, 12, 23, 17)),
        AssignmentTimelineStatus.completed);
  });
}
