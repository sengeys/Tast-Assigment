import 'package:material_ui/material_ui.dart';

enum TemplateScheduleMode {
  single,
  oneDay,
  multipleDays,
}

class TemplateSession {
  const TemplateSession({
    required this.date,
    required this.start,
    required this.end,
  });

  final DateTime date;
  final TimeOfDay start;
  final TimeOfDay end;

  TemplateSession copyWith({
    DateTime? date,
    TimeOfDay? start,
    TimeOfDay? end,
  }) =>
      TemplateSession(
        date: date ?? this.date,
        start: start ?? this.start,
        end: end ?? this.end,
      );

  Map<String, Object?> toMap() => {
        'date': _dateString(date),
        'start_time': _timeString(start),
        'end_time': _timeString(end),
      };

  @override
  bool operator ==(Object other) =>
      other is TemplateSession &&
      other.date == date &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(date, start, end);

  static TemplateSession? tryParse(Object? value) {
    if (value is! Map) return null;
    final session = Map<String, dynamic>.from(value);
    final date = DateTime.tryParse((session['date'] ?? '').toString());
    final start = _parseTime(session['start_time']);
    final end = _parseTime(session['end_time']);
    if (date == null || start == null || end == null) return null;
    return TemplateSession(date: date, start: start, end: end);
  }
}

TemplateScheduleMode templateScheduleModeFromRecord(
  Map<String, dynamic> record,
) =>
    switch (record['schedule_mode']) {
      'oneDay' => TemplateScheduleMode.oneDay,
      'multipleDays' => TemplateScheduleMode.multipleDays,
      _ => TemplateScheduleMode.single,
    };

List<TemplateSession> templateSessionsFromRecord(
  Map<String, dynamic> record,
) {
  final storedSessions = record['schedule_sessions'];
  if (storedSessions is List) {
    final sessions = storedSessions
        .map(TemplateSession.tryParse)
        .whereType<TemplateSession>()
        .toList();
    if (sessions.isNotEmpty) return sessions;
  }

  final date = DateTime.tryParse((record['task_date'] ?? '').toString());
  final start =
      _parseTime(record['start_time']) ?? _parseTimeMinute(record['start_min']);
  final end =
      _parseTime(record['end_time']) ?? _parseTimeMinute(record['end_min']);
  if (date == null || start == null || end == null) return const [];
  return [TemplateSession(date: date, start: start, end: end)];
}

String _dateString(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _timeString(TimeOfDay time) => '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

TimeOfDay? _parseTime(Object? value) {
  if (value is! String) return null;
  final parts = value.split(':');
  if (parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null || hour < 0 || hour > 23) return null;
  if (minute < 0 || minute > 59) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

TimeOfDay? _parseTimeMinute(Object? value) {
  if (value is! int || value < 0 || value >= 24 * 60) return null;
  return TimeOfDay(hour: value ~/ 60, minute: value % 60);
}
