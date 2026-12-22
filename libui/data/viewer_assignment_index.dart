Map<String, Map<String, Object?>> buildViewerAssignmentRecords({
  required int historyId,
  required Map<String, Object?> history,
  required List<Map<String, Object?>> staff,
  required List<Map<String, Object?>> preachers,
  required List<Map<String, Object?>> preceptGivers,
}) {
  final records = <String, Map<String, Object?>>{};
  final participantRoles = <String, List<String>>{};

  for (final entry in [
    ('staff', staff),
    ('preacher', preachers),
    ('precept giver', preceptGivers),
  ]) {
    for (final person in entry.$2) {
      final staffId = person['staff_id'];
      if (staffId is! int || staffId <= 0) {
        throw StateError('Assignment participant has an invalid staff ID.');
      }

      final id = '${historyId}_$staffId';
      final record = records.putIfAbsent(
        id,
        () => {
          'history_id': historyId,
          'staff_id': staffId,
          'staff_name': (person['staff_name'] ?? '').toString(),
          'staff_names': (history['staff_names'] ?? '').toString(),
          'title': (history['title'] ?? '').toString(),
          'task_date': (history['task_date'] ?? '').toString(),
          'start_min': history['start_min'],
          'end_min': history['end_min'],
          'leader': (history['leader'] ?? '').toString(),
          'place': (history['place'] ?? '').toString(),
          'note': (history['note'] ?? '').toString(),
          'message': (history['message'] ?? '').toString(),
          'schedule_sessions': history['schedule_sessions'],
        },
      );
      final roles = participantRoles.putIfAbsent(id, () => []);
      if (!roles.contains(entry.$1)) roles.add(entry.$1);
      record['participant_roles'] = roles;
    }
  }

  return records;
}

Set<int> enabledViewerStaffIds(
  Iterable<Map<String, Object?>> profiles,
) {
  final staffIds = <int>{};
  for (final profile in profiles) {
    final staffId = profile['staffId'];
    if (profile['enabled'] == true &&
        profile['role'] == 'viewer' &&
        staffId is int &&
        staffId > 0) {
      staffIds.add(staffId);
    }
  }
  return staffIds;
}

bool viewerAssignmentHasOwnName(Map<String, Object?> assignment) {
  final ownName = (assignment['staff_name'] ?? '').toString().trim();
  if (ownName.isEmpty) return false;

  final names = (assignment['staff_names'] ?? '').toString().trim();
  if (names.isEmpty) return true;

  final assignedNames = names.split(', ').map((name) => name.trim());
  return assignedNames.contains(ownName);
}
