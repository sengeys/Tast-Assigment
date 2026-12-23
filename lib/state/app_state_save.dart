part of 'app_state.dart';

extension _AppStateSave on AppState {
  Future<bool> _copyAndSave() async {
    _sanitizeAssignments();
    final sessions = draftSessions;
    for (var i = 0; i < sessions.length; i++) {
      if (_min(sessions[i].end) <= _min(sessions[i].start)) return false;
      if (sessions.skip(i + 1).any((other) => _overlaps(sessions[i], other))) {
        return false;
      }
    }
    if (preachDharma && selectedPreachers.isEmpty) return false;
    if (preceptsType != null && selectedPreceptGivers.isEmpty) {
      return false;
    }
    if ((await findLeaderConflicts()).isNotEmpty) return false;
    if ((await findConflicts()).isNotEmpty) return false;
    final msg = buildMessage();
    await Clipboard.setData(ClipboardData(text: msg));
    final db = await Db.instance;
    final sMin = start == null ? null : _min(start!);
    final eMin = end == null ? null : _min(end!);
    final row = <String, Object?>{
      'title': title,
      'task_date': _dateStr,
      'staff_names': _eligibleAttendees
          .map((x) => (x['name'] ?? '').toString())
          .join(', '),
      'leader': leaderName ?? '',
      'leader_id': leaderId,
      'preach_dharma': preachDharma ? 1 : 0,
      'precepts_type': preceptsType ?? '',
      'place': place ?? '',
      'message': msg,
      'note': note.trim(),
      'start_min': sMin,
      'end_min': eMin,
      'reminder_preset_id': reminderPresetId,
    };
    final templateId = template?['id'];
    final archiveTemporary =
        template?['is_temporary'] == 1 &&
        template?['archived'] != 1 &&
        templateId is int;
    await db.transaction((txn) async {
      final int hid;
      if (editingId == null) {
        hid = await txn.insert('task_history', {
          ...row,
          'created_at': DateTime.now().toIso8601String(),
        });
      } else {
        hid = editingId!;
        final updated = await txn.update(
          'task_history',
          row,
          where: 'id = ?',
          whereArgs: [hid],
        );
        if (updated != 1) throw StateError('Assignment $hid no longer exists');
        await txn.delete(
          'task_staff',
          where: 'history_id = ?',
          whereArgs: [hid],
        );
        await txn.delete(
          'task_preachers',
          where: 'history_id = ?',
          whereArgs: [hid],
        );
        await txn.delete(
          'task_precept_givers',
          where: 'history_id = ?',
          whereArgs: [hid],
        );
      }
      await Db.replaceSchedule(txn, 'history', hid, draftSessions);
      for (final x in _eligibleSelectedStaff) {
        await txn.insert('task_staff', {
          'history_id': hid,
          'staff_id': x['id'],
          'staff_name': x['name'],
          'task_date': _dateStr,
          'start_min': sMin,
          'end_min': eMin,
          'direct': directInvites.contains(x['id']) ? 1 : 0,
        });
      }
      for (final x in selectedPreachers) {
        await txn.insert('task_preachers', {
          'history_id': hid,
          'staff_id': x['id'],
          'staff_name': x['name'],
        });
      }
      for (final x in selectedPreceptGivers) {
        await txn.insert('task_precept_givers', {
          'history_id': hid,
          'staff_id': x['id'],
          'staff_name': x['name'],
        });
      }
      if (archiveTemporary) {
        await txn.update(
          'templates',
          {'archived': 1},
          where: 'id = ? AND is_temporary = 1 AND archived = 0',
          whereArgs: [templateId],
        );
      }
    });
    editingId = null;
    await load();
    await NotificationService.instance.rescheduleAll();
    return true;
  }
}
