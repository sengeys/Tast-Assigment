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

part 'app_state_draft.dart';
part 'app_state_message.dart';
part 'app_state_schedule.dart';
part 'app_state_save.dart';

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
  Future<void> startEdit(Map<String, dynamic> h) => _startEdit(h);

  void startFromTemplate(Map<String, dynamic>? t) => _startFromTemplate(t);

  Future<void> saveAsTemplate(String name) => _saveAsTemplate(name);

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

  String lengthOfTitle() => _lengthOfTitle();

  String buildMessage() => _buildMessage();

  List<TemplateSession> get draftSessions => _draftSessions;

  void setScheduledSessions(List<TemplateSession> sessions) =>
      _setScheduledSessions(sessions);

  Future<void> refreshBusyStaffIds() => _refreshBusyStaffIds();

  Future<List<Map<String, dynamic>>> findLeaderConflicts() =>
      _findLeaderConflicts();

  /// រកព្រះសង្ឃដែលបានជ្រើស ដែលមានបុណ្យផ្សេងជាន់ម៉ោងនៅថ្ងៃដូចគ្នា
  Future<List<Map<String, dynamic>>> findConflicts() => _findConflicts();

  /// return false បើមានបុណ្យជាន់ម៉ោង (មិនរក្សាទុក)
  Future<bool> copyAndSave() => _copyAndSave();

  void _notifyChanged() => notifyListeners();
}
