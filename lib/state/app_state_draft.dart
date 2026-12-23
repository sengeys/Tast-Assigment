part of 'app_state.dart';

extension _AppStateDraft on AppState {
  Future<void> _startEdit(Map<String, dynamic> h) async {
    final db = await Db.instance;
    final rows = await db.query(
      'task_staff',
      where: 'history_id = ?',
      whereArgs: [h['id']],
    );
    final preacherRows = await db.query(
      'task_preachers',
      where: 'history_id = ?',
      whereArgs: [h['id']],
    );
    final preceptGiverRows = await db.query(
      'task_precept_givers',
      where: 'history_id = ?',
      whereArgs: [h['id']],
    );
    editingId = h['id'] as int;
    template = null;
    title = (h['title'] ?? '').toString();
    note = (h['note'] ?? '').toString();
    selected
      ..clear()
      ..addAll(
        rows
            .map((r) => r['staff_id'])
            .whereType<int>()
            .where(
              (id) => staff.any(
                (x) => x['id'] == id && canAttendWithMonks(x['status']),
              ),
            ),
      );
    directInvites
      ..clear()
      ..addAll(
        rows
            .where((r) => r['direct'] == 1)
            .map((r) => r['staff_id'])
            .whereType<int>()
            .where(selected.contains),
      );
    directInviteEnabled = directInvites.isNotEmpty;
    preacherIds
      ..clear()
      ..addAll(
        preacherRows
            .map((r) => r['staff_id'])
            .whereType<int>()
            .where(
              (id) => staff.any(
                (x) => x['id'] == id && canAttendWithMonks(x['status']),
              ),
            ),
      );
    preceptGiverIds
      ..clear()
      ..addAll(
        preceptGiverRows
            .map((r) => r['staff_id'])
            .whereType<int>()
            .where(
              (id) => staff.any(
                (x) => x['id'] == id && canAttendWithMonks(x['status']),
              ),
            ),
      );
    preachDharma = h['preach_dharma'] == 1;
    final savedPreceptsType = (h['precepts_type'] ?? '').toString();
    preceptsType = preceptsTypes.contains(savedPreceptsType)
        ? savedPreceptsType
        : null;
    busyStaffIds = {};
    date =
        DateTime.tryParse((h['task_date'] ?? '').toString()) ?? DateTime.now();
    TimeOfDay? t(Object? m) =>
        m == null ? null : TimeOfDay(hour: (m as int) ~/ 60, minute: m % 60);
    start = t(h['start_min']);
    end = t(h['end_min']);
    final savedSessions = templateSessionsFromRecord(h);
    scheduledSessions = savedSessions.length > 1 ? savedSessions : [];
    leaderId = null;
    final ln = (h['leader'] ?? '').toString();
    final storedLeaderId = h['leader_id'];
    for (final l in leaders) {
      final matchesLeader = storedLeaderId == null
          ? l['name'] == ln
          : l['id'] == storedLeaderId;
      if (matchesLeader && canAttendAsLeader(l['status'])) {
        leaderId = l['id'] as int;
      }
    }
    final pl = (h['place'] ?? '').toString();
    place = pl.isEmpty ? null : pl;
    reminderPresetId = h['reminder_preset_id']?.toString();
    _notifyChanged();
  }

  void _startFromTemplate(Map<String, dynamic>? t) {
    editingId = null;
    template = t;
    title = t?['title'] ?? '';
    note = (t?['note'] ?? '').toString();
    selected.clear();
    directInvites.clear();
    directInviteEnabled = false;
    preacherIds.clear();
    preceptGiverIds.clear();
    busyStaffIds = {};
    preachDharma = false;
    preceptsType = null;
    date =
        DateTime.tryParse((t?['task_date'] ?? '').toString()) ?? DateTime.now();
    start = parseTime(t?['start_time']);
    end = parseTime(t?['end_time']);
    final savedSessions = templateSessionsFromRecord(t ?? const {});
    scheduledSessions = savedSessions.length > 1 ? savedSessions : [];
    if (scheduledSessions.isNotEmpty) {
      date = scheduledSessions.first.date;
      start = scheduledSessions.first.start;
      end = scheduledSessions.first.end;
    }
    final templateLeaderId = t?['leader_id'];
    leaderId =
        leaders.any(
          (leader) =>
              leader['id'] == templateLeaderId &&
              canAttendAsLeader(leader['status']),
        )
        ? templateLeaderId as int?
        : null;
    place = t?['place'];
    reminderPresetId =
        t?['reminder_preset_id']?.toString() ??
        (t?['is_temporary'] == 1 ? 'evening' : null);
    _notifyChanged();
  }

  /// រក្សាទុកការចាត់តាំងបច្ចុប្បន្ន ជាគំរូថ្មី (ព័ត៌មានពេញលេញ)
  Future<void> _saveAsTemplate(String name) async {
    _sanitizeAssignments();
    final roleSet = staff
        .where(
          (x) => selected.contains(x['id']) && canAttendWithMonks(x['status']),
        )
        .map((x) => (x['role'] ?? '').toString())
        .where((r) => r.isNotEmpty)
        .toSet();
    final role = roleSet.length == 1
        ? roleSet.first
        : (template?['role'] ?? '').toString();
    await Db.saveTemplate({
      'title': name,
      'role': role,
      'start_time': fmtTime(start),
      'end_time': fmtTime(end),
      'leader_id': leaderId,
      'place': place ?? '',
      'note': note.trim(),
      'is_temporary': 0,
      'archived': 0,
      'task_date': DateFormat('yyyy-MM-dd').format(date),
      'reminder_preset_id': reminderPresetId,
    }, draftSessions);
    await load();
  }
}
