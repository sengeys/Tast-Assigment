part of 'app_state.dart';

extension _AppStateSchedule on AppState {
  int _min(TimeOfDay t) => t.hour * 60 + t.minute;
  String get _dateStr => DateFormat('yyyy-MM-dd').format(date);

  List<TemplateSession> get _draftSessions {
    if (scheduledSessions.isNotEmpty) return List.of(scheduledSessions);
    if (start == null || end == null) return [];
    return [TemplateSession(date: date, start: start!, end: end!)];
  }

  void _setScheduledSessions(List<TemplateSession> sessions) {
    if (sessions.isEmpty) throw ArgumentError('Schedule must not be empty');
    final ordered = [...sessions]
      ..sort((a, b) {
        final day = DateTime(
          a.date.year,
          a.date.month,
          a.date.day,
        ).compareTo(DateTime(b.date.year, b.date.month, b.date.day));
        return day == 0 ? _min(a.start).compareTo(_min(b.start)) : day;
      });
    scheduledSessions = ordered.length > 1 ? ordered : [];
    date = ordered.first.date;
    start = ordered.first.start;
    end = ordered.first.end;
    _notifyChanged();
  }

  bool _overlaps(TemplateSession a, TemplateSession b) =>
      a.date.year == b.date.year &&
      a.date.month == b.date.month &&
      a.date.day == b.date.day &&
      _min(a.start) < _min(b.end) &&
      _min(b.start) < _min(a.end);

  Future<List<Map<String, dynamic>>> _conflictingHistories() async {
    final sessions = draftSessions;
    if (sessions.isEmpty) return [];
    final histories = await Db.all('task_history');
    return histories.where((record) {
      if (record['id'] == editingId) return false;
      return templateSessionsFromRecord(
        record,
      ).any((existing) => sessions.any((draft) => _overlaps(existing, draft)));
    }).toList();
  }

  Future<void> _refreshBusyStaffIds() async {
    final ids = (await _conflictingHistories()).map((row) => row['id']).toSet();
    final rows = [
      ...await Db.all('task_staff'),
      ...await Db.all('task_preachers', orderBy: 'history_id'),
      ...await Db.all('task_precept_givers', orderBy: 'history_id'),
    ];
    busyStaffIds = rows
        .where((row) => ids.contains(row['history_id']))
        .map((row) => row['staff_id'])
        .whereType<int>()
        .toSet();
    _notifyChanged();
  }

  Future<List<Map<String, dynamic>>> _findLeaderConflicts() async {
    if (leaderId == null) return [];
    final name = leaderName;
    if (name == null) return [];
    final conflicts = <Map<String, dynamic>>[];
    for (final record in await _conflictingHistories()) {
      if (record['leader_id'] != leaderId &&
          !(record['leader_id'] == null && record['leader'] == name)) {
        continue;
      }
      for (final session in templateSessionsFromRecord(record)) {
        if (draftSessions.any((draft) => _overlaps(session, draft))) {
          conflicts.add({
            'title': record['title'],
            'task_date': DateFormat('yyyy-MM-dd').format(session.date),
            'start_min': _min(session.start),
            'end_min': _min(session.end),
          });
        }
      }
    }
    return conflicts;
  }

  Future<List<Map<String, dynamic>>> _findConflicts() async {
    final ids = <int>{
      ..._eligibleSelectedStaff.map((x) => x['id']).whereType<int>(),
      ...selectedPreachers.map((x) => x['id']).whereType<int>(),
      ...selectedPreceptGivers.map((x) => x['id']).whereType<int>(),
    }.toList();
    if (ids.isEmpty) return [];
    final histories = {
      for (final record in await _conflictingHistories()) record['id']: record,
    };
    final attendance = [
      ...await Db.all('task_staff'),
      ...await Db.all('task_preachers', orderBy: 'history_id'),
      ...await Db.all('task_precept_givers', orderBy: 'history_id'),
    ];
    final conflicts = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final row in attendance) {
      final history = histories[row['history_id']];
      if (history == null || !ids.contains(row['staff_id'])) continue;
      for (final session in templateSessionsFromRecord(history)) {
        if (!draftSessions.any((draft) => _overlaps(session, draft))) continue;
        final key =
            '${row['history_id']}:${row['staff_id']}:${session.date}:${_min(session.start)}';
        if (!seen.add(key)) continue;
        conflicts.add({
          'staff_id': row['staff_id'],
          'staff_name': row['staff_name'],
          'title': history['title'],
          'task_date': DateFormat('yyyy-MM-dd').format(session.date),
          'start_min': _min(session.start),
          'end_min': _min(session.end),
        });
      }
    }
    return conflicts;
  }
}
