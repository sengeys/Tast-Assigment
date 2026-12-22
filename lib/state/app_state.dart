// State ទូទៅរបស់ App (Provider): ទិន្នន័យ, Draft ការចាត់តាំង, សារ, ការពិនិត្យជាន់ម៉ោង
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../core/khmer.dart';
import '../core/khmer_lunar.dart';
import '../core/preaching.dart';
import '../core/roles.dart';
import '../core/statuses.dart';
import '../core/template_schedule.dart';
import '../data/db.dart';
import '../data/local_preferences.dart';
import '../services/notification_service.dart';

enum AppLanguage {
  khmer('km', 'ខ្មែរ'),
  english('en', 'English');

  const AppLanguage(this.code, this.label);
  final String code;
  final String label;
}

class AppState extends ChangeNotifier {
  static const themeSeeds = <Color>[
    Colors.teal,
    Colors.blue,
    Colors.deepPurple,
    Colors.deepOrange,
  ];
  static const _themeSeedKey = 'appThemeSeedIndex';
  static const _languageKey = 'appLanguage';

  LocalPreferences get _preferences => LocalPreferences.instance;
  int _themeSeedIndex = 0;
  AppLanguage _language = AppLanguage.khmer;
  bool _hasLoaded = false;

  Color get themeSeed => themeSeeds[_themeSeedIndex];
  AppLanguage get language => _language;
  bool hasLoadedInitialSnapshot(String table) => _hasLoaded;

  List<Map<String, dynamic>> staff = [],
      leaders = [],
      templates = [],
      places = [],
      history = [],
      taskStaff = [],
      taskPreachers = [],
      taskPreceptGivers = [];

  // current task draft
  Map<String, dynamic>? template;
  String title = '';
  String note = ''; // បញ្ជាក់
  final Set<int> selected = {};
  final Set<int> directInvites = {};
  bool directInviteEnabled = false;
  final Set<int> preacherIds = {};
  final Set<int> preceptGiverIds = {};
  Set<int> busyStaffIds = {};
  bool preachDharma = false;
  String? preceptsType;
  DateTime date = DateTime.now();
  TimeOfDay? start, end;
  List<TemplateSession> scheduledSessions = [];
  int? leaderId;
  String? place;
  String? reminderPresetId;

  Future<void> load() async {
    final savedLanguage = await _preferences.getString(_languageKey);
    for (final language in AppLanguage.values) {
      if (language.code == savedLanguage) _language = language;
    }
    final savedThemeIndex = await _preferences.getInt(_themeSeedKey);
    if (savedThemeIndex != null &&
        savedThemeIndex >= 0 &&
        savedThemeIndex < themeSeeds.length) {
      _themeSeedIndex = savedThemeIndex;
    }
    await Db.applyAnnualVassaUpdate();
    staff = List.of(await Db.all('staff'))..sort(compareStaff);
    leaders = await Db.all('leaders');
    templates = await Db.all('templates');
    places = await Db.all('places');
    history = await Db.all(
      'task_history',
      orderBy: 'task_date DESC, start_min DESC, id DESC',
    );
    taskStaff = await Db.all('task_staff', orderBy: 'history_id');
    taskPreachers = await Db.all('task_preachers', orderBy: 'history_id');
    taskPreceptGivers = await Db.all(
      'task_precept_givers',
      orderBy: 'history_id',
    );
    _hasLoaded = true;
    notifyListeners();
  }

  Future<void> setThemeSeed(int index) async {
    if (index < 0 || index >= themeSeeds.length) {
      throw RangeError.index(index, themeSeeds, 'index');
    }

    await _preferences.setInt(_themeSeedKey, index);
    _themeSeedIndex = index;
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    await _preferences.setString(_languageKey, language.code);
    _language = language;
    notifyListeners();
  }

  int? editingId; // មានតម្លៃ = កំពុងកែប្រវត្តិការចាត់តាំងមួយ

  /// ផ្ទុកទិន្នន័យការចាត់តាំងចាស់ ចូលក្នុង Form ដើម្បីកែប្រែ
  Future<void> startEdit(Map<String, dynamic> h) async {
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
        rows.map((r) => r['staff_id']).whereType<int>().where(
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
        preacherRows.map((r) => r['staff_id']).whereType<int>().where(
              (id) => staff.any(
                (x) => x['id'] == id && canAttendWithMonks(x['status']),
              ),
            ),
      );
    preceptGiverIds
      ..clear()
      ..addAll(
        preceptGiverRows.map((r) => r['staff_id']).whereType<int>().where(
              (id) => staff.any(
                (x) => x['id'] == id && canAttendWithMonks(x['status']),
              ),
            ),
      );
    preachDharma = h['preach_dharma'] == 1;
    final savedPreceptsType = (h['precepts_type'] ?? '').toString();
    preceptsType =
        preceptsTypes.contains(savedPreceptsType) ? savedPreceptsType : null;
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
      final matchesLeader =
          storedLeaderId == null ? l['name'] == ln : l['id'] == storedLeaderId;
      if (matchesLeader && canAttendAsLeader(l['status'])) {
        leaderId = l['id'] as int;
      }
    }
    final pl = (h['place'] ?? '').toString();
    place = pl.isEmpty ? null : pl;
    reminderPresetId = h['reminder_preset_id']?.toString();
    notifyListeners();
  }

  void startFromTemplate(Map<String, dynamic>? t) {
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
    leaderId = leaders.any(
      (leader) =>
          leader['id'] == templateLeaderId &&
          canAttendAsLeader(leader['status']),
    )
        ? templateLeaderId as int?
        : null;
    place = t?['place'];
    reminderPresetId = t?['reminder_preset_id']?.toString() ??
        (t?['is_temporary'] == 1 ? 'evening' : null);
    notifyListeners();
  }

  /// រក្សាទុកការចាត់តាំងបច្ចុប្បន្ន ជាគំរូថ្មី (ព័ត៌មានពេញលេញ)
  Future<void> saveAsTemplate(String name) async {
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

  List<String> get roles {
    final r = staff
        .map((s) => (s['role'] ?? '') as String)
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList();
    r.sort((a, b) {
      final c = roleRank(a).compareTo(roleRank(b));
      return c != 0 ? c : a.compareTo(b);
    });
    return r;
  }

  List<Map<String, dynamic>> get _eligibleSelectedStaff => staff
      .where(
        (s) => selected.contains(s['id']) && canAttendWithMonks(s['status']),
      )
      .toList();

  List<String> get selectedNames =>
      _eligibleSelectedStaff.map((s) => s['name'] as String).toList();

  List<Map<String, dynamic>> get selectedPreachers => !preachDharma
      ? []
      : staff
          .where(
            (s) =>
                preacherIds.contains(s['id']) &&
                canAttendWithMonks(s['status']),
          )
          .toList();

  List<Map<String, dynamic>> get selectedPreceptGivers => preceptsType == null
      ? []
      : staff
          .where(
            (s) =>
                preceptGiverIds.contains(s['id']) &&
                selected.contains(s['id']) &&
                canAttendWithMonks(s['status']),
          )
          .toList();

  List<Map<String, dynamic>> get _eligibleAttendees {
    final peopleById = <int, Map<String, dynamic>>{};
    for (final person in [
      ..._eligibleSelectedStaff,
      ...selectedPreachers,
      ...selectedPreceptGivers,
    ]) {
      final id = person['id'];
      if (id is int) peopleById[id] = person;
    }
    return peopleById.values.toList();
  }

  void _sanitizeAssignments() {
    final eligibleStaffIds = staff
        .where((x) => canAttendWithMonks(x['status']))
        .map((x) => x['id'])
        .whereType<int>()
        .toSet();
    selected.removeWhere((id) => !eligibleStaffIds.contains(id));
    directInvites.removeWhere((id) => !selected.contains(id));
    preacherIds.removeWhere((id) => !eligibleStaffIds.contains(id));
    preceptGiverIds.removeWhere(
      (id) => !eligibleStaffIds.contains(id) || !selected.contains(id),
    );
    if (preceptsType != null && !preceptsTypes.contains(preceptsType)) {
      preceptsType = null;
    }
    if (!preachDharma) preacherIds.clear();
    if (preceptsType == null) preceptGiverIds.clear();
    if (leaderId != null &&
        !leaders.any(
          (x) => x['id'] == leaderId && canAttendAsLeader(x['status']),
        )) {
      leaderId = null;
    }
  }

  String? get leaderName {
    for (final l in leaders) {
      if (l['id'] == leaderId && canAttendAsLeader(l['status'])) {
        return l['name'];
      }
    }
    return null;
  }

  void toggle(int id) {
    if (selected.contains(id)) {
      selected.remove(id);
      directInvites.remove(id);
    } else {
      selected.add(id);
    }
    notifyListeners();
  }

  void toggleDirectInvite(int id) {
    if (!selected.contains(id)) return;
    directInvites.contains(id)
        ? directInvites.remove(id)
        : directInvites.add(id);
    notifyListeners();
  }

  void update(void Function() f) {
    f();
    notifyListeners();
  }

  String lengthOfTitle() {
    const middleText = ' ⋆⋅𖤓⋅⋆ ';
    final sideCount = title.characters.length + 2;
    final sideText = '-' * (sideCount > 0 ? sideCount : 0);
    return sideText + middleText + sideText;
  }

  String buildMessage() {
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
              '${khDate(session.date)} · ${khTime(session.start)} - ${khTime(session.end)}',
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

  int _min(TimeOfDay t) => t.hour * 60 + t.minute;
  String get _dateStr => DateFormat('yyyy-MM-dd').format(date);

  List<TemplateSession> get draftSessions {
    if (scheduledSessions.isNotEmpty) return List.of(scheduledSessions);
    if (start == null || end == null) return [];
    return [TemplateSession(date: date, start: start!, end: end!)];
  }

  void setScheduledSessions(List<TemplateSession> sessions) {
    if (sessions.isEmpty) throw ArgumentError('Schedule must not be empty');
    final ordered = [...sessions]..sort((a, b) {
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
    notifyListeners();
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

  Future<void> refreshBusyStaffIds() async {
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
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> findLeaderConflicts() async {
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

  /// រកព្រះសង្ឃដែលបានជ្រើស ដែលមានបុណ្យផ្សេងជាន់ម៉ោងនៅថ្ងៃដូចគ្នា
  Future<List<Map<String, dynamic>>> findConflicts() async {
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

  /// return false បើមានបុណ្យជាន់ម៉ោង (មិនរក្សាទុក)
  Future<bool> copyAndSave() async {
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
    final archiveTemporary = template?['is_temporary'] == 1 &&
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
