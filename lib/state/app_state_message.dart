part of 'app_state.dart';

extension _AppStateMessage on AppState {
  String _lengthOfTitle() {
    const middleText = ' ⋆⋅𖤓⋅⋆ ';
    final sideCount = title.characters.length + 2;
    final sideText = '-' * (sideCount > 0 ? sideCount : 0);
    return sideText + middleText + sideText;
  }

  String _buildMessage() {
    final selectedStaff = _eligibleSelectedStaff;
    final names = selectedStaff.map((s) => s['name'] as String).toList();
    final b = StringBuffer()
      ..writeln('᯽⋆⊱ $title ${kh(_eligibleAttendees.length)} អង្គ ⊰⋆᯽')
      ..writeln(('  ') + lengthOfTitle())
      ..writeln();
    for (var i = 0; i < names.length; i++) {
      final staff = selectedStaff[i];
      b
        ..writeln(
          '${kh(i + 1)}. '
          '${formatStaffName(staff, includeRole: false)}'
          '${directInvites.contains(staff['id']) ? ' (ផ្ទាល់)' : ''}',
        )
        ..writeln();
    }

    if (names.isNotEmpty) {
      b.writeln(lengthOfTitle());
    }

    if (preachDharma && selectedPreachers.isNotEmpty) {
      final preacherNames = selectedPreachers
          .map((x) => formatStaffName(x, includeRole: false))
          .join(' និង ');
      b
        ..writeln('👏 សម្ដែងធម្មទេសនាដោយ ៖ $preacherNames')
        ..writeln();
    }
    if (preceptsType != null && selectedPreceptGivers.isNotEmpty) {
      final preceptsNames = selectedPreceptGivers
          .map((x) => formatStaffName(x, includeRole: false))
          .join(' និង ');
      final preceptsLabel = switch (preceptsType) {
        preceptsNissaya => '👏 ប្រទាននិច្ចសីល',
        preceptsUposatha => '👏 ប្រទានឧបោសថសីល',
        preceptsBoth => '👏 ប្រទាននិច្ចសីល និងឧបោសថសីល',
        _ => '',
      };
      if (preceptsLabel.isNotEmpty) {
        b
          ..writeln('$preceptsLabelដោយ ៖ $preceptsNames')
          ..writeln();
      }
    }
    if (scheduledSessions.isNotEmpty) {
      b
        ..writeln('⏰ កាលវិភាគ:')
        ..writeln(
          [
            for (final session in scheduledSessions)
              '${khDate(session.date)} · ${khTime(session.start)}',
          ].join('\n'),
        )
        ..writeln();
    } else if (start != null) {
      final t = khTime(start!);
      b
        ..writeln('⏰ ( ម៉ោង : $t )')
        ..writeln();
    }
    if (leaderName != null) {
      b
        ..writeln('👨‍🦳 អាចារ្យ : ( $leaderName )')
        ..writeln();
    }
    if (place != null && place!.isNotEmpty) {
      b
        ..writeln('📍 ទីតាំង : ( $place )')
        ..writeln();
    }
    if (note.trim().isNotEmpty) {
      b
        ..writeln('✏️ បញ្ជាក់: ${note.trim()}')
        ..writeln();
    }
    b
      ..writeln('🗓 ( ${khDateFull(date)} )')
      ..writeln()
      ..writeln('✧⊰⋆ ${khDate(date)} ⋆⊱✧')
      ..write('───⋆⊱༻𖥸༺⊰⋆───');
    return b.toString();
  }
}
