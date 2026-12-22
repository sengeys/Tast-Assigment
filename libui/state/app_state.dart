// State ទូទៅរបស់ App (Provider): ទិន្នន័យ, Draft ការចាត់តាំង, សារ, ការពិនិត្យជាន់ម៉ោង
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/access_control.dart';
import '../core/khmer.dart';
import '../core/khmer_lunar.dart';
import '../core/preaching.dart';
import '../core/roles.dart';
import '../core/statuses.dart';
import '../core/template_schedule.dart';
import '../data/db.dart';
import '../services/notification_service.dart';
import '../services/onesignal_delivery_service.dart';
import '../services/telegram_service.dart';

class AppState extends ChangeNotifier {
  AppState({
    Color? initialThemeSeed,
    this.authorization = const AppAuthorization(
      uid: '',
      role: AppRole.editor,
      staffId: null,
      enabled: true,
    ),
  }) {
    final initialThemeIndex =
        initialThemeSeed == null ? -1 : themeSeeds.indexOf(initialThemeSeed);
    if (initialThemeIndex >= 0) _themeSeedIndex = initialThemeIndex;
  }

  final AppAuthorization authorization;
  String? lastAssignmentNotificationError;

  static const _databaseTables = [
    'staff',
    'leaders',
    'templates',
    'places',
    'task_history',
    'task_staff',
    'task_preachers',
    'task_precept_givers',
  ];

  static const themeSeeds = <Color>[
    Colors.teal,
    Colors.blue,
    Colors.deepPurple,
    Colors.deepOrange,
  ];
  static const _themeSeedKey = 'appThemeSeedIndex';

  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();
  final List<StreamSubscription<List<Map<String, dynamic>>>>
      _databaseSubscriptions = [];
  final Set<String> _receivedInitialSnapshots = {};
  Completer<void> _initialDataLoaded = Completer<void>();
  int _themeSeedIndex = 0;
  bool _databaseSyncStarted = false;
  bool _disposed = false;
  Future<void>? _loadFuture;

  Color get themeSeed => themeSeeds[_themeSeedIndex];
  bool hasLoadedInitialSnapshot(String table) =>
      _receivedInitialSnapshots.contains(table);
  bool get hasLoadedHistory => hasLoadedInitialSnapshot('task_history');

  static Future<Color> loadThemeSeed() async {
    final savedThemeIndex =
        await SharedPreferencesAsync().getInt(_themeSeedKey);
    if (savedThemeIndex == null ||
        savedThemeIndex < 0 ||
        savedThemeIndex >= themeSeeds.length) {
      return themeSeeds.first;
    }
    return themeSeeds[savedThemeIndex];
  }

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
  TemplateSession? _primaryScheduledSession;
  int? leaderId;
  String? place;
  String? reminderPresetId;

  Future<void> load() {
    // Reuse live subscriptions instead of fetching the collections again.
    if (_databaseSyncStarted) return _loadFuture ?? Future<void>.value();
    return _loadFuture ??= _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      _themeSeedIndex = themeSeeds.indexOf(await loadThemeSeed());
      if (authorization.role == AppRole.owner ||
          authorization.role == AppRole.admin) {
        await Db.applyAnnualVassaUpdate();
      }
      if (_disposed) return;
      await _startDatabaseSync();
      notifyListeners();
    } catch (error) {
      Db.reportError(error);
    } finally {
      if (!_databaseSyncStarted) _loadFuture = null;
    }
  }

  Future<void> _waitForInitialLoad() async {
    final pendingLoad = _loadFuture;
    if (pendingLoad != null) await pendingLoad;
  }

  List<Map<String, dynamic>> _sortHistory(
    Iterable<Map<String, dynamic>> records,
  ) =>
      List.of(records)
        ..sort((a, b) {
          final dateComparison = (b['task_date'] ?? '')
              .toString()
              .compareTo((a['task_date'] ?? '').toString());
          if (dateComparison != 0) return dateComparison;
          final startComparison =
              _compareOptionalInts(a['start_min'], b['start_min']);
          if (startComparison != 0) return -startComparison;
          return -_compareOptionalInts(a['id'], b['id']);
        });

  int _compareOptionalInts(Object? left, Object? right) {
    if (left is! int) return right is! int ? 0 : 1;
    if (right is! int) return -1;
    return left.compareTo(right);
  }

  Future<void> _startDatabaseSync() async {
    if (_databaseSyncStarted) return _initialDataLoaded.future;
    _databaseSyncStarted = true;
    try {
      for (final table in _databaseTables) {
        _databaseSubscriptions.add(
          Db.watchAll(table).listen(
            (records) {
              if (_disposed) return;
              switch (table) {
                case 'staff':
                  staff = List.of(records)..sort(compareStaff);
                case 'leaders':
                  leaders = records;
                case 'templates':
                  templates = records;
                case 'places':
                  places = records;
                case 'task_history':
                  history = _sortHistory(records);
                case 'task_staff':
                  taskStaff = records;
                case 'task_preachers':
                  taskPreachers = records;
                case 'task_precept_givers':
                  taskPreceptGivers = records;
              }
              _receivedInitialSnapshots.add(table);
              if (_receivedInitialSnapshots.length == _databaseTables.length &&
                  !_initialDataLoaded.isCompleted) {
                _initialDataLoaded.complete();
              }
              notifyListeners();
            },
            onError: (Object error, StackTrace stackTrace) {
              if (_initialDataLoaded.isCompleted) {
                Db.reportError(error);
              } else {
                _initialDataLoaded.completeError(error, stackTrace);
              }
            },
          ),
        );
      }
      await _initialDataLoaded.future;
    } catch (_) {
      _databaseSyncStarted = false;
      for (final subscription in _databaseSubscriptions) {
        unawaited(subscription.cancel());
      }
      _databaseSubscriptions.clear();
      _receivedInitialSnapshots.clear();
      _initialDataLoaded = Completer<void>();
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_databaseSyncStarted && !_initialDataLoaded.isCompleted) {
      _initialDataLoaded.completeError(
        StateError('App state disposed before initial data loaded.'),
      );
    }
    for (final subscription in _databaseSubscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  Future<void> setThemeSeed(int index) async {
    if (index < 0 || index >= themeSeeds.length) {
      throw RangeError.index(index, themeSeeds, 'index');
    }
    await _preferences.setInt(_themeSeedKey, index);
    _themeSeedIndex = index;
    notifyListeners();
  }

  int? editingId; // មានតម្លៃ = កំពុងកែប្រវត្តិការចាត់តាំងមួយ

  /// ផ្ទុកទិន្នន័យការចាត់តាំងចាស់ ចូលក្នុង Form ដើម្បីកែប្រែ
  Future<void> startEdit(Map<String, dynamic> h) async {
    final historyId = h['id'] as int;
    final rows = await Db.forHistory('task_staff', historyId);
    final preacherRows = await Db.forHistory('task_preachers', historyId);
    final preceptGiverRows =
        await Db.forHistory('task_precept_givers', historyId);
    editingId = historyId;
    template = null;
    title = (h['title'] ?? '').toString();
    note = (h['note'] ?? '').toString();
    selected
      ..clear()
      ..addAll(rows.map((r) => r['staff_id']).whereType<int>().where((id) =>
          staff.any((x) => x['id'] == id && canAttendWithMonks(x['status']))));
    directInvites
      ..clear()
      ..addAll(rows
          .where((r) => r['direct'] == 1)
          .map((r) => r['staff_id'])
          .whereType<int>()
          .where(selected.contains));
    directInviteEnabled = directInvites.isNotEmpty;
    preacherIds
      ..clear()
      ..addAll(preacherRows.map((r) => r['staff_id']).whereType<int>().where(
          (id) => staff
              .any((x) => x['id'] == id && canAttendWithMonks(x['status']))));
    preceptGiverIds
      ..clear()
      ..addAll(preceptGiverRows
          .map((r) => r['staff_id'])
          .whereType<int>()
          .where((id) => staff
              .any((x) => x['id'] == id && canAttendWithMonks(x['status']))));
    preachDharma = h['preach_dharma'] == 1;
    final savedPreceptsType = (h['precepts_type'] ?? '').toString();
    preceptsType =
        preceptsTypes.contains(savedPreceptsType) ? savedPreceptsType : null;
    busyStaffIds = {};
    TimeOfDay? t(Object? m) =>
        m == null ? null : TimeOfDay(hour: (m as int) ~/ 60, minute: m % 60);
    final savedSessions = templateSessionsFromRecord(h);
    if (h['schedule_sessions'] is List && savedSessions.length > 1) {
      savedSessions.sort((left, right) {
        final dateComparison = DateFormat('yyyy-MM-dd')
            .format(left.date)
            .compareTo(DateFormat('yyyy-MM-dd').format(right.date));
        return dateComparison != 0
            ? dateComparison
            : _min(left.start).compareTo(_min(right.start));
      });
      scheduledSessions = savedSessions;
      _primaryScheduledSession = scheduledSessions.first;
      date = _primaryScheduledSession!.date;
      start = _primaryScheduledSession!.start;
      end = _primaryScheduledSession!.end;
    } else {
      date = DateTime.tryParse((h['task_date'] ?? '').toString()) ??
          DateTime.now();
      start = t(h['start_min']);
      end = t(h['end_min']);
      scheduledSessions = [];
      _primaryScheduledSession = null;
    }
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
    scheduledSessions = templateSessionsFromRecord(t ?? const {});
    if (scheduledSessions.isNotEmpty) {
      _primaryScheduledSession = scheduledSessions.first;
      date = _primaryScheduledSession!.date;
      start = _primaryScheduledSession!.start;
      end = _primaryScheduledSession!.end;
    } else {
      _primaryScheduledSession = null;
      date = DateTime.tryParse((t?['task_date'] ?? '').toString()) ??
          DateTime.now();
      start = parseTime(t?['start_time']);
      end = parseTime(t?['end_time']);
    }
    final templateLeaderId = t?['leader_id'];
    leaderId = leaders.any((leader) =>
            leader['id'] == templateLeaderId &&
            canAttendAsLeader(leader['status']))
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
        .where((x) =>
            selected.contains(x['id']) && canAttendWithMonks(x['status']))
        .map((x) => (x['role'] ?? '').toString())
        .where((r) => r.isNotEmpty)
        .toSet();
    final role = roleSet.length == 1
        ? roleSet.first
        : (template?['role'] ?? '').toString();
    final inferredScheduleMode = scheduledSessions.length <= 1
        ? TemplateScheduleMode.single.name
        : scheduledSessions
                    .map((session) =>
                        DateFormat('yyyy-MM-dd').format(session.date))
                    .toSet()
                    .length >
                1
            ? TemplateScheduleMode.multipleDays.name
            : TemplateScheduleMode.oneDay.name;
    final scheduleFields = scheduledSessions.isEmpty
        ? const <String, Object?>{}
        : <String, Object?>{
            'schedule_mode': template?['schedule_mode'] ?? inferredScheduleMode,
            'schedule_sessions': [
              for (final session in scheduledSessions) session.toMap(),
            ],
          };
    await Db.insert('templates', {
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
      ...scheduleFields,
    });
    await _waitForInitialLoad();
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
          (s) => selected.contains(s['id']) && canAttendWithMonks(s['status']))
      .toList();

  List<String> get selectedNames =>
      _eligibleSelectedStaff.map((s) => s['name'] as String).toList();

  List<Map<String, dynamic>> get selectedPreachers => !preachDharma
      ? []
      : staff
          .where((s) =>
              preacherIds.contains(s['id']) && canAttendWithMonks(s['status']))
          .toList();

  List<Map<String, dynamic>> get selectedPreceptGivers => preceptsType == null
      ? []
      : staff
          .where((s) =>
              preceptGiverIds.contains(s['id']) &&
              selected.contains(s['id']) &&
              canAttendWithMonks(s['status']))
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
        (id) => !eligibleStaffIds.contains(id) || !selected.contains(id));
    if (preceptsType != null && !preceptsTypes.contains(preceptsType)) {
      preceptsType = null;
    }

    if (!preachDharma) preacherIds.clear();
    if (preceptsType == null) preceptGiverIds.clear();
    if (leaderId != null &&
        !leaders.any(
            (x) => x['id'] == leaderId && canAttendAsLeader(x['status']))) {
      leaderId = null;
    }
  }

  Future<void> _deliverAssignmentNotifications(String historyId) async {
    final errors = <String>[];
    var oneSignalDelivered = 0;
    var telegramDelivered = 0;

    try {
      final result = await OneSignalDeliveryService.instance.deliverAssignment(
        historyId,
      );
      oneSignalDelivered = result.targetedViewerCount;
    } on OneSignalDeliveryException catch (error, stackTrace) {
      errors.add('OneSignal: ${error.message}');
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'OneSignal assignment delivery',
        ),
      );
    }

    try {
      final result = await TelegramService.instance.deliverAssignment(
        historyId,
      );
      telegramDelivered = result.chatCount;
    } on TelegramServiceException catch (error, stackTrace) {
      errors.add('Telegram: ${error.message}');
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Telegram assignment delivery',
        ),
      );
    }

    if (errors.isNotEmpty) {
      lastAssignmentNotificationError = errors.join('\n');
    } else if (oneSignalDelivered == 0 && telegramDelivered == 0) {
      lastAssignmentNotificationError =
          'មិនមាន Viewer ឬ Telegram chat ដែលអាចទទួលសារសម្រាប់ការចាត់តាំងនេះទេ។';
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
    final primarySession = _primaryScheduledSession;
    if (primarySession != null) {
      final index = scheduledSessions.indexOf(primarySession);
      if (index >= 0) {
        final updatedSession = primarySession.copyWith(
          date: date,
          start: start,
          end: end,
        );
        scheduledSessions[index] = updatedSession;
        _primaryScheduledSession = updatedSession;
        scheduledSessions.sort((left, right) {
          final dateComparison = DateFormat('yyyy-MM-dd')
              .format(left.date)
              .compareTo(DateFormat('yyyy-MM-dd').format(right.date));
          return dateComparison != 0
              ? dateComparison
              : _min(left.start).compareTo(_min(right.start));
        });
      }
    }
    notifyListeners();
  }

  void setScheduledSessions(List<TemplateSession> sessions) {
    if (sessions.isEmpty) {
      throw ArgumentError.value(sessions, 'sessions', 'Must not be empty.');
    }
    final orderedSessions = [...sessions]..sort((left, right) {
        final dateComparison = DateFormat('yyyy-MM-dd')
            .format(left.date)
            .compareTo(DateFormat('yyyy-MM-dd').format(right.date));
        return dateComparison != 0
            ? dateComparison
            : _min(left.start).compareTo(_min(right.start));
      });
    scheduledSessions = orderedSessions;
    _primaryScheduledSession = orderedSessions.first;
    date = _primaryScheduledSession!.date;
    start = _primaryScheduledSession!.start;
    end = _primaryScheduledSession!.end;
    notifyListeners();
  }

  String lengthOfTitle() {
    const middleText = ' ⋆⋅𖤓⋅⋆ ';
    final sideCount = title.characters.length + 2;
    final sideText = '-' * (sideCount > 0 ? sideCount : 0);
    return sideText + middleText + sideText;
  }

  String buildMessage() {
    if (scheduledSessions.length <= 1) {
      return _buildMessageFor(date, start);
    }
    final orderedSessions = [...scheduledSessions]..sort((left, right) {
        final dateComparison = DateFormat('yyyy-MM-dd')
            .format(left.date)
            .compareTo(DateFormat('yyyy-MM-dd').format(right.date));
        return dateComparison != 0
            ? dateComparison
            : _min(left.start).compareTo(_min(right.start));
      });
    final firstSession = orderedSessions.first;
    return _buildMessageFor(firstSession.date, firstSession.start);
  }

  String _buildMessageFor(DateTime messageDate, TimeOfDay? messageStart) {
    final selectedStaff = _eligibleSelectedStaff..sort(compareStaffByVassa);
    final names = selectedStaff.map((s) => s['name'] as String).toList();
    final b = StringBuffer()
      ..writeln('᯽⋆⊱ $title ${kh(_eligibleAttendees.length)} អង្គ ⊰⋆᯽')
      ..writeln(('  ') + lengthOfTitle())
      ..writeln();
    for (var i = 0; i < names.length; i++) {
      final staff = selectedStaff[i];
      b
        ..writeln('${kh(i + 1)}. '
            '${formatStaffName(staff, includeRole: false)}'
            '${directInvites.contains(staff['id']) ? ' (ផ្ទាល់)' : ''}')
        ..writeln();
    }

    if (names.isNotEmpty) {
      b.writeln(lengthOfTitle());
    }

    if (preachDharma && selectedPreachers.isNotEmpty) {
      final preacherNames = selectedPreachers..sort(compareStaffByVassa);
      final formattedPreacherNames = preacherNames
          .map((x) => formatStaffName(x, includeRole: false))
          .join(' និង ');
      b
        ..writeln('👏 សម្ដែងធម្មទេសនាដោយ ៖ $formattedPreacherNames')
        ..writeln();
    }
    if (preceptsType != null && selectedPreceptGivers.isNotEmpty) {
      final preceptGivers = selectedPreceptGivers..sort(compareStaffByVassa);
      final preceptsNames = preceptGivers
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
    if (messageStart != null) {
      final t = khTime(messageStart);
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
      ..writeln('🗓 ( ${khDateFull(messageDate)} )')
      ..writeln()
      ..writeln('✧⊰⋆ ${khDate(messageDate)} ⋆⊱✧')
      ..write('───⋆⊱༻𖥸༺⊰⋆───');
    return b.toString();
  }

  int _min(TimeOfDay t) => t.hour * 60 + t.minute;
  String get _dateStr => DateFormat('yyyy-MM-dd').format(date);

  List<TemplateSession> _historySessions(Map<String, dynamic> record) =>
      templateSessionsFromRecord(record);

  bool _sessionOverlapsDraft(TemplateSession session) =>
      session.date.year == date.year &&
      session.date.month == date.month &&
      session.date.day == date.day &&
      _min(session.start) < _min(end!) &&
      _min(session.end) > _min(start!);

  Future<void> refreshBusyStaffIds() async {
    if (start == null || end == null) {
      busyStaffIds = {};
      notifyListeners();
      return;
    }
    await _waitForInitialLoad();
    final histories = {
      for (final record in history) record['id']: record,
    };
    final assignments = [...taskStaff, ...taskPreachers, ...taskPreceptGivers];
    busyStaffIds = assignments
        .where((record) {
          final history = histories[record['history_id']];
          return history != null &&
              history['id'] != editingId &&
              _historySessions(history).any(_sessionOverlapsDraft);
        })
        .map((record) => record['staff_id'])
        .whereType<int>()
        .toSet();
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> findLeaderConflicts() async {
    if (leaderId == null || start == null || end == null) return [];
    await _waitForInitialLoad();
    final name = leaderName;
    if (name == null) return [];
    final conflicts = <Map<String, dynamic>>[];
    for (final record in history) {
      final storedLeaderId = record['leader_id'];
      final leaderMatches = storedLeaderId == leaderId ||
          (storedLeaderId == null && record['leader'] == name);
      if (!leaderMatches || record['id'] == editingId) continue;
      final session =
          _historySessions(record).where(_sessionOverlapsDraft).firstOrNull;
      if (session == null) continue;
      conflicts.add({
        'title': record['title'],
        'start_min': _min(session.start),
        'end_min': _min(session.end),
      });
    }
    return conflicts;
  }

  /// រកព្រះសង្ឃដែលបានជ្រើស ដែលមានបុណ្យផ្សេងជាន់ម៉ោងនៅថ្ងៃដូចគ្នា
  Future<List<Map<String, dynamic>>> findConflicts() async {
    if (start == null || end == null) return [];
    await _waitForInitialLoad();
    final ids = <int>{
      ..._eligibleSelectedStaff.map((x) => x['id']).whereType<int>(),
      ...selectedPreachers.map((x) => x['id']).whereType<int>(),
      ...selectedPreceptGivers.map((x) => x['id']).whereType<int>(),
    }.toList();
    if (start == null || end == null || ids.isEmpty) return [];
    final histories = {for (final record in history) record['id']: record};
    final attendance = <String, Map<String, dynamic>>{};
    for (final entry in [
      for (final record in taskStaff) (record, 'direct'),
      for (final record in taskPreachers) (record, 'sermon'),
      for (final record in taskPreceptGivers) (record, 'precept'),
    ]) {
      final record = entry.$1;
      final staffId = record['staff_id'];
      final historyId = record['history_id'];
      if (staffId is! int) continue;
      final key = '$historyId:$staffId';
      final participation = attendance.putIfAbsent(
        key,
        () => {
          'history_id': historyId,
          'staff_id': staffId,
          'staff_name': record['staff_name'],
          'direct': 0,
          'sermon': 0,
          'precept': 0,
        },
      );
      participation[entry.$2] = 1;
    }

    final conflicts = <Map<String, dynamic>>[];
    for (final record in attendance.values) {
      final history = histories[record['history_id']];
      if (history == null ||
          !ids.contains(record['staff_id']) ||
          history['id'] == editingId) {
        continue;
      }
      final session =
          _historySessions(history).where(_sessionOverlapsDraft).firstOrNull;
      if (session == null) continue;
      conflicts.add({
        'staff_id': record['staff_id'],
        'staff_name': record['staff_name'],
        'start_min': _min(session.start),
        'end_min': _min(session.end),
        'title': history['title'],
      });
    }
    return conflicts;
  }

  /// return false បើមានបុណ្យជាន់ម៉ោង (មិនរក្សាទុក)
  Future<bool> copyAndSave({bool saveHistory = true}) async {
    lastAssignmentNotificationError = null;
    _sanitizeAssignments();
    if (preachDharma && selectedPreachers.isEmpty) return false;
    if (preceptsType != null && selectedPreceptGivers.isEmpty) {
      return false;
    }
    if (scheduledSessions.length > 1) {
      return _copyAndSaveScheduledSessions(saveHistory: saveHistory);
    }
    if ((await findLeaderConflicts()).isNotEmpty) return false;
    if ((await findConflicts()).isNotEmpty) return false;
    final msg = buildMessage();
    await Clipboard.setData(ClipboardData(text: msg));
    if (!saveHistory) return true;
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
    final isNewAssignment = editingId == null;
    final historyId = await Db.saveAssignment(
      history: {
        ...row,
        if (editingId == null) 'created_at': DateTime.now().toIso8601String(),
      },
      staff: [
        for (final person in _eligibleSelectedStaff)
          {
            'staff_id': person['id'],
            'staff_name': person['name'],
            'task_date': _dateStr,
            'start_min': sMin,
            'end_min': eMin,
            'direct': directInvites.contains(person['id']) ? 1 : 0,
          },
      ],
      preachers: [
        for (final person in selectedPreachers)
          {'staff_id': person['id'], 'staff_name': person['name']},
      ],
      preceptGivers: [
        for (final person in selectedPreceptGivers)
          {'staff_id': person['id'], 'staff_name': person['name']},
      ],
      editingId: editingId,
      temporaryTemplateId: archiveTemporary ? templateId : null,
    );
    editingId = null;
    if (historyId.isEmpty) {
      throw StateError('Firestore did not create an assignment history id.');
    }
    if (isNewAssignment) {
      await _deliverAssignmentNotifications(historyId);
    }
    await load();
    if (authorization.role == AppRole.owner ||
        authorization.role == AppRole.admin) {
      await NotificationService.instance.rescheduleAll();
    }
    return true;
  }

  Future<bool> _copyAndSaveScheduledSessions({
    required bool saveHistory,
  }) async {
    final sessions = [...scheduledSessions]..sort((left, right) {
        final dateComparison = DateFormat('yyyy-MM-dd')
            .format(left.date)
            .compareTo(DateFormat('yyyy-MM-dd').format(right.date));
        if (dateComparison != 0) return dateComparison;
        return _min(left.start).compareTo(_min(right.start));
      });

    for (var index = 0; index < sessions.length; index++) {
      final session = sessions[index];
      if (_min(session.end) <= _min(session.start)) return false;
      for (final other in sessions.skip(index + 1)) {
        final sameDate = session.date.year == other.date.year &&
            session.date.month == other.date.month &&
            session.date.day == other.date.day;
        if (sameDate &&
            _min(session.start) < _min(other.end) &&
            _min(other.start) < _min(session.end)) {
          return false;
        }
      }
    }

    final originalDate = date;
    final originalStart = start;
    final originalEnd = end;
    try {
      for (final session in sessions) {
        date = session.date;
        start = session.start;
        end = session.end;
        if ((await findLeaderConflicts()).isNotEmpty ||
            (await findConflicts()).isNotEmpty) {
          return false;
        }
      }
    } finally {
      date = originalDate;
      start = originalStart;
      end = originalEnd;
    }

    await Clipboard.setData(ClipboardData(text: buildMessage()));
    if (!saveHistory) return true;

    final staffNames = _eligibleAttendees
        .map((person) => (person['name'] ?? '').toString())
        .join(', ');
    final firstSession = sessions.first;
    final firstDate = DateFormat('yyyy-MM-dd').format(firstSession.date);
    final scheduleMode = template?['schedule_mode']?.toString() ??
        (sessions
                    .map((session) =>
                        DateFormat('yyyy-MM-dd').format(session.date))
                    .toSet()
                    .length >
                1
            ? TemplateScheduleMode.multipleDays.name
            : TemplateScheduleMode.oneDay.name);
    final assignments = [
      AssignmentSaveData(
        history: {
          'title': title,
          'task_date': firstDate,
          'staff_names': staffNames,
          'leader': leaderName ?? '',
          'leader_id': leaderId,
          'preach_dharma': preachDharma ? 1 : 0,
          'precepts_type': preceptsType ?? '',
          'place': place ?? '',
          'message': _buildMessageFor(firstSession.date, firstSession.start),
          'note': note.trim(),
          'start_min': _min(firstSession.start),
          'end_min': _min(firstSession.end),
          'reminder_preset_id': reminderPresetId,
          'schedule_mode': scheduleMode,
          'schedule_sessions': [
            for (final session in sessions) session.toMap(),
          ],
          if (editingId == null) 'created_at': DateTime.now().toIso8601String(),
        },
        staff: [
          for (final session in sessions)
            for (final person in _eligibleSelectedStaff)
              {
                'staff_id': person['id'],
                'staff_name': person['name'],
                'task_date': DateFormat('yyyy-MM-dd').format(session.date),
                'start_min': _min(session.start),
                'end_min': _min(session.end),
                'direct': directInvites.contains(person['id']) ? 1 : 0,
              },
        ],
        preachers: [
          for (final person in selectedPreachers)
            {
              'staff_id': person['id'],
              'staff_name': person['name'],
            },
        ],
        preceptGivers: [
          for (final person in selectedPreceptGivers)
            {
              'staff_id': person['id'],
              'staff_name': person['name'],
            },
        ],
      ),
    ];
    final templateId = template?['id'];
    final archiveTemporary = template?['is_temporary'] == 1 &&
        template?['archived'] != 1 &&
        templateId is int;
    final isNewAssignment = editingId == null;
    final historyIds = await Db.saveAssignments(
      assignments: assignments,
      editingId: editingId,
      temporaryTemplateId: archiveTemporary ? templateId : null,
    );
    if (historyIds.length != 1 || historyIds.single.isEmpty) {
      throw StateError('Firestore did not create the scheduled assignment.');
    }
    editingId = null;

    if (isNewAssignment) {
      await _deliverAssignmentNotifications(historyIds.single);
    }
    await load();
    if (authorization.role == AppRole.owner ||
        authorization.role == AppRole.admin) {
      await NotificationService.instance.rescheduleAll();
    }
    return true;
  }
}
