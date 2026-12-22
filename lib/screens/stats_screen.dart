// អេក្រង់ស្ថិតិការទៅធ្វើការ
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../core/khmer.dart';
import '../core/roles.dart';
import '../core/staff_avatar_color.dart';
import '../core/statuses.dart';
import '../core/template_schedule.dart';
import '../data/local_preferences.dart';
import '../state/app_state.dart';

// ---------------- Statistics ----------------
const _khMonths = [
  'មករា',
  'កុម្ភៈ',
  'មីនា',
  'មេសា',
  'ឧសភា',
  'មិថុនា',
  'កក្កដា',
  'សីហា',
  'កញ្ញា',
  'តុលា',
  'វិច្ឆិកា',
  'ធ្នូ',
];

enum StatPeriod { day, month, year, all }

enum StatSort { most, least, name }

enum StatParticipation { all, direct, indirect, sermon, precepts }

class _ChartPoint {
  const _ChartPoint(this.date, this.count);

  final DateTime date;
  final int count;
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  static const _sanghaFilter = '__sangha_group__';
  static const _vassaFilter = '__vassa_order__';
  static const _hiddenFestivalTitlesKey = 'statsHiddenFestivalTitles';

  StatPeriod period = StatPeriod.month;
  StatSort sort = StatSort.most; // ពេលចូលដំបូង: ច្រើនជាងគេមុន
  DateTime anchor = DateTime.now();
  String? roleFilter; // null = ទាំងអស់ (គ្រប់តួនាទី)
  StatParticipation participationFilter = StatParticipation.all;
  List<Map<String, dynamic>> rows = [];
  List<_ChartPoint> chartData = [];
  int taskCount = 0;
  bool loading = true;
  bool hasLoaded = false;
  String? _loadError;
  int _loadGeneration = 0;
  final _preferences = LocalPreferences.instance;
  Set<String> _hiddenFestivalTitles = {};
  bool _hiddenSettingsLoaded = false;
  AppState? _listenedState;

  int _countFor(Map<String, dynamic> row) {
    return switch (participationFilter) {
      StatParticipation.all => row['c'] as int,
      StatParticipation.direct => row['direct_c'] as int,
      StatParticipation.indirect => row['indirect_c'] as int,
      StatParticipation.sermon => row['sermon_c'] as int,
      StatParticipation.precepts => row['precept_c'] as int,
    };
  }

  int _roleFilterCount(String? role) {
    if (role == null || role == _vassaFilter) return rows.length;
    if (role == _sanghaFilter) {
      return rows.where((row) => isSanghaRole(row['role'])).length;
    }
    return rows.where((row) => matchesRoleFilter(row['role'], role)).length;
  }

  String _roleFilterName(String role) => switch (role) {
        _sanghaFilter => 'គណៈសង្ឃ',
        _vassaFilter => 'វស្សា',
        _ => role,
      };

  Widget _roleFilterMenuItem({
    required String label,
    required int count,
    required bool selected,
  }) {
    final color = selected ? Theme.of(context).colorScheme.primary : null;
    return Row(
      children: [
        if (selected)
          Icon(Icons.check_circle_outline, size: 20, color: color)
        else
          const SizedBox(width: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        Text('(${kh(count)})', style: TextStyle(color: color)),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadHiddenFestivalTitles());
  }

  Future<void> _loadHiddenFestivalTitles() async {
    try {
      _hiddenFestivalTitles =
          (await _preferences.getStringList(_hiddenFestivalTitlesKey) ?? [])
              .toSet();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('មិនអាចផ្ទុកការកំណត់ស្ថិតិបានទេ៖ $error')),
      );
    }

    if (!mounted) return;
    _hiddenSettingsLoaded = true;
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = context.read<AppState>();
    if (_listenedState != state) {
      _listenedState?.removeListener(_onAppStateChanged);
      _listenedState = state;
      state.addListener(_onAppStateChanged);
    }
  }

  @override
  void dispose() {
    _listenedState?.removeListener(_onAppStateChanged);
    super.dispose();
  }

  void _onAppStateChanged() {
    if (_hiddenSettingsLoaded) _load();
  }

  List<String> _festivalTitles(Iterable<Map<String, dynamic>> history) {
    final titles = <String>{};
    for (final record in history) {
      final title = (record['title'] ?? '').toString().trim();
      if (title.isNotEmpty) titles.add(title);
    }
    return titles.toList()..sort();
  }

  Future<void> _toggleFestivalVisibility(String title) async {
    final updatedHiddenTitles = Set<String>.of(_hiddenFestivalTitles);
    if (!updatedHiddenTitles.add(title)) {
      updatedHiddenTitles.remove(title);
    }
    final hiddenTitlesToSave = updatedHiddenTitles.toList()..sort();
    try {
      await _preferences.setStringList(
        _hiddenFestivalTitlesKey,
        hiddenTitlesToSave,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('មិនអាចរក្សាទុកការកំណត់បានទេ៖ $error')),
      );
      return;
    }

    if (!mounted) return;
    setState(() => _hiddenFestivalTitles = updatedHiddenTitles);
    _load();
  }

  (String?, String?) get range {
    final f = DateFormat('yyyy-MM-dd');
    switch (period) {
      case StatPeriod.day:
        final s = f.format(anchor);
        return (s, s);
      case StatPeriod.month:
        return (
          f.format(DateTime(anchor.year, anchor.month, 1)),
          f.format(DateTime(anchor.year, anchor.month + 1, 0)),
        );
      case StatPeriod.year:
        return (
          f.format(DateTime(anchor.year, 1, 1)),
          f.format(DateTime(anchor.year, 12, 31)),
        );
      case StatPeriod.all:
        return (null, null);
    }
  }

  String get label {
    switch (period) {
      case StatPeriod.day:
        return khDate(anchor);
      case StatPeriod.month:
        return 'ខែ${_khMonths[anchor.month - 1]} ឆ្នាំ${kh(anchor.year)}';
      case StatPeriod.year:
        return 'ឆ្នាំ ${kh(anchor.year)}';
      case StatPeriod.all:
        return 'ទាំងអស់';
    }
  }

  void _shift(int dir) {
    switch (period) {
      case StatPeriod.day:
        anchor = anchor.add(Duration(days: dir));
      case StatPeriod.month:
        anchor = DateTime(anchor.year, anchor.month + dir, 1);
      case StatPeriod.year:
        anchor = DateTime(anchor.year + dir, anchor.month, 1);
      case StatPeriod.all:
        return;
    }
    _load();
  }

  void _load() {
    final generation = ++_loadGeneration;
    setState(() {
      loading = true;
      _loadError = null;
    });
    unawaited(_loadData(generation));
  }

  Future<void> _loadData(int generation) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || generation != _loadGeneration) return;

    try {
      final r = range;
      final state = context.read<AppState>();
      final staff = state.staff;
      final histories = state.history
          .map((record) => _historyForRange(record, r))
          .nonNulls
          .toList();
      final attendance = _attendanceRecords(state);
      final hiddenHistoryIds = histories
          .where(
            (record) => _hiddenFestivalTitles.contains(
              record['title']?.toString().trim(),
            ),
          )
          .map((record) => record['id'])
          .toSet();
      final visibleHistories = histories
          .where((record) => !hiddenHistoryIds.contains(record['id']))
          .toList();
      final visibleHistoryIds =
          visibleHistories.map((record) => record['id']).toSet();
      final hiddenStaffIds = <int>{};
      Map<String, int> emptyCounts() => {
            'c': 0,
            'direct_c': 0,
            'indirect_c': 0,
            'sermon_c': 0,
            'precept_c': 0,
          };
      final countsByStaff = <int, Map<String, int>>{};
      for (var index = 0; index < attendance.length; index++) {
        final record = attendance[index];
        final historyId = record['history_id'];
        if (hiddenHistoryIds.contains(historyId)) {
          hiddenStaffIds.add(record['staff_id'] as int);
        }
        if (visibleHistoryIds.contains(historyId)) {
          final staffId = record['staff_id'] as int;
          final counts = countsByStaff.putIfAbsent(staffId, emptyCounts);
          counts['c'] = counts['c']! + 1;
          if (record['direct'] == 1) {
            counts['direct_c'] = counts['direct_c']! + 1;
          } else {
            counts['indirect_c'] = counts['indirect_c']! + 1;
          }
          if (record['sermon'] == 1) {
            counts['sermon_c'] = counts['sermon_c']! + 1;
          }
          if (record['precept'] == 1) {
            counts['precept_c'] = counts['precept_c']! + 1;
          }
        }

        if (index > 0 && index % 256 == 0) {
          await Future<void>.delayed(Duration.zero);
          if (!mounted || generation != _loadGeneration) return;
        }
      }

      final data = <Map<String, dynamic>>[];
      for (var index = 0; index < staff.length; index++) {
        final person = staff[index];
        if (hiddenStaffIds.contains(person['id']) &&
            !countsByStaff.containsKey(person['id'])) {
          continue;
        }
        final counts = countsByStaff[person['id']] ?? emptyCounts();
        if (!shouldIncludeMonkInStats(
          status: person['status'],
          attendanceCount: counts['c']!,
        )) {
          continue;
        }
        data.add({
          'id': person['id'],
          'name': person['name'],
          'role': person['role'],
          'age': person['age'],
          ...counts,
        });

        if (index > 0 && index % 256 == 0) {
          await Future<void>.delayed(Duration.zero);
          if (!mounted || generation != _loadGeneration) return;
        }
      }
      final chart = _loadChartData(visibleHistories);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        rows = data;
        taskCount = visibleHistories.length;
        chartData = chart;
        loading = false;
        hasLoaded = true;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        loading = false;
        _loadError = error.toString();
      });
    }
  }

  bool _withinRange(Object? value, (String?, String?) dateRange) {
    if (value == null) return false;
    final taskDate = value.toString();
    return dateRange.$1 == null ||
        (taskDate.compareTo(dateRange.$1!) >= 0 &&
            taskDate.compareTo(dateRange.$2!) <= 0);
  }

  Map<String, dynamic>? _historyForRange(
    Map<String, dynamic> record,
    (String?, String?) dateRange,
  ) {
    final sessions = templateSessionsFromRecord(record)
        .where(
          (session) => _withinRange(
            DateFormat('yyyy-MM-dd').format(session.date),
            dateRange,
          ),
        )
        .toList()
      ..sort((a, b) {
        final date = a.date.compareTo(b.date);
        if (date != 0) return date;
        return (a.start.hour * 60 + a.start.minute).compareTo(
          b.start.hour * 60 + b.start.minute,
        );
      });
    if (sessions.isNotEmpty) {
      final session = sessions.first;
      return {
        ...record,
        'task_date': DateFormat('yyyy-MM-dd').format(session.date),
        'start_min': session.start.hour * 60 + session.start.minute,
        'end_min': session.end.hour * 60 + session.end.minute,
      };
    }
    if (record['schedule_sessions'] is List) return null;
    return _withinRange(record['task_date'], dateRange) ? record : null;
  }

  List<Map<String, dynamic>> _attendanceRecords(AppState state) {
    final merged = <String, Map<String, dynamic>>{};
    for (final entry in [
      for (final record in state.taskStaff) (record, 'direct'),
      for (final record in state.taskPreachers) (record, 'sermon'),
      for (final record in state.taskPreceptGivers) (record, 'precept'),
    ]) {
      final record = entry.$1;
      final staffId = record['staff_id'];
      if (staffId is! int) continue;
      final historyId = record['history_id'];
      final key = '$historyId:$staffId';
      final attendance = merged.putIfAbsent(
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
      if (entry.$2 == 'direct') {
        if (record['direct'] == 1) attendance['direct'] = 1;
      } else {
        attendance[entry.$2] = 1;
      }
    }
    return merged.values.toList();
  }

  List<_ChartPoint> _loadChartData(List<Map<String, dynamic>> histories) {
    final counts = <int, int>{};
    switch (period) {
      case StatPeriod.day:
        for (final record in histories) {
          final minute = record['start_min'];
          if (minute is int) {
            final hour = minute ~/ 60;
            counts[hour] = (counts[hour] ?? 0) + 1;
          }
        }
        return List.generate(
          24,
          (hour) => _ChartPoint(
            DateTime(anchor.year, anchor.month, anchor.day, hour),
            counts[hour] ?? 0,
          ),
        );
      case StatPeriod.month:
        for (final record in histories) {
          final taskDate = DateTime.tryParse(
            (record['task_date'] ?? '').toString(),
          );
          if (taskDate != null) {
            counts[taskDate.day] = (counts[taskDate.day] ?? 0) + 1;
          }
        }
        final days = DateTime(anchor.year, anchor.month + 1, 0).day;
        return List.generate(
          days,
          (index) => _ChartPoint(
            DateTime(anchor.year, anchor.month, index + 1),
            counts[index + 1] ?? 0,
          ),
        );
      case StatPeriod.year:
        for (final record in histories) {
          final taskDate = DateTime.tryParse(
            (record['task_date'] ?? '').toString(),
          );
          if (taskDate != null) {
            counts[taskDate.month] = (counts[taskDate.month] ?? 0) + 1;
          }
        }
        return List.generate(
          12,
          (index) => _ChartPoint(
            DateTime(anchor.year, index + 1),
            counts[index + 1] ?? 0,
          ),
        );
      case StatPeriod.all:
        if (histories.isEmpty) return [];
        final dates = histories
            .map(
              (record) =>
                  DateTime.tryParse((record['task_date'] ?? '').toString()),
            )
            .whereType<DateTime>()
            .toList()
          ..sort();
        if (dates.isEmpty) return [];
        final first = DateTime(dates.first.year, dates.first.month);
        final last = DateTime(dates.last.year, dates.last.month);
        for (final date in dates) {
          final key = date.year * 12 + date.month;
          counts[key] = (counts[key] ?? 0) + 1;
        }
        final monthCount =
            (last.year - first.year) * 12 + last.month - first.month + 1;
        return List.generate(monthCount, (index) {
          final date = DateTime(first.year, first.month + index);
          return _ChartPoint(date, counts[date.year * 12 + date.month] ?? 0);
        });
    }
  }

  Future<void> _showDetail(Map<String, dynamic> row) async {
    final r = range;
    final histories = {
      for (final record in context.read<AppState>().history)
        record['id']: record,
    };
    final d = _attendanceRecords(context.read<AppState>()).where((record) {
      if (record['staff_id'] != row['id']) return false;
      final history = histories[record['history_id']];
      if (history == null || _historyForRange(history, r) == null) {
        return false;
      }
      if (_hiddenFestivalTitles.contains(
        history['title']?.toString().trim(),
      )) {
        return false;
      }
      return switch (participationFilter) {
        StatParticipation.all => true,
        StatParticipation.direct => record['direct'] == 1,
        StatParticipation.indirect => record['direct'] == 0,
        StatParticipation.sermon => record['sermon'] == 1,
        StatParticipation.precepts => record['precept'] == 1,
      };
    }).map((record) {
      final history = _historyForRange(
        histories[record['history_id']]!,
        r,
      )!;
      return {
        'title': history['title'],
        'place': history['place'],
        'task_date': history['task_date'],
        'start_min': history['start_min'],
        'end_min': history['end_min'],
        'schedule_sessions': history['schedule_sessions'],
        'direct': record['direct'],
        'sermon': record['sermon'],
        'precept': record['precept'],
      };
    }).toList()
      ..sort((a, b) {
        final dateComparison = (b['task_date'] ?? '').toString().compareTo(
              (a['task_date'] ?? '').toString(),
            );
        if (dateComparison != 0) return dateComparison;
        return -_compareOptionalMinutes(a['start_min'], b['start_min']);
      });
    if (!mounted) return;
    String time(Map<String, dynamic> x) {
      final a = x['start_min'], b = x['end_min'];
      if (a == null || b == null) return '';
      return ' • ${khTime(TimeOfDay(hour: a ~/ 60, minute: a % 60))}';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, ctrl) => Column(
          children: [
            ListTile(
              title: Text(
                '${formatStaffName(row)} — ${kh(d.length)} ដង',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(label),
            ),
            const Divider(height: 1),
            Expanded(
              child: d.isEmpty
                  ? const Center(child: Text('មិនមានប្រវត្តិការទៅបុណ្យ'))
                  : ListView.builder(
                      controller: ctrl,
                      itemCount: d.length,
                      itemBuilder: (_, i) {
                        final place = (d[i]['place'] ?? '').toString();
                        final labels = [
                          if (d[i]['direct'] == 1) 'ផ្ទាល់',
                          if (d[i]['sermon'] == 1) 'ទេសនា',
                          if (d[i]['precept'] == 1) 'ប្រទានសីល',
                        ];
                        final sessions = templateSessionsFromRecord(d[i]);
                        final scheduleText = sessions.isEmpty
                            ? 'ថ្ងៃ${khDate(DateTime.parse(d[i]['task_date'] as String))}${time(d[i])}'
                            : sessions
                                .map(
                                  (session) =>
                                      'ថ្ងៃ${khDate(session.date)} • ${khTime(session.start)}',
                                )
                                .join('\n');
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${d[i]['title']}${place.isEmpty ? '' : ' • នៅ $place'}'
                            '${labels.isEmpty ? '' : ' (${labels.join(' • ')})'}',
                          ),
                          subtitle: Text(scheduleText),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  int _compareOptionalMinutes(Object? left, Object? right) {
    if (left is! int) return right is! int ? 0 : 1;
    if (right is! int) return -1;
    return left.compareTo(right);
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final roles = appState.roles;
    final filterRoles = [
      _sanghaFilter,
      ...roles.where((role) => !isSanghaRole(role)),
    ];
    var list = rows
        .where(
          (x) =>
              roleFilter == null ||
              roleFilter == _vassaFilter ||
              (roleFilter == _sanghaFilter
                  ? isSanghaRole(x['role'])
                  : matchesRoleFilter(x['role'], roleFilter)),
        )
        .where(
          (x) =>
              participationFilter == StatParticipation.all || _countFor(x) > 0,
        )
        .toList();
    if (roleFilter == _vassaFilter) {
      list.sort(compareStaffByVassa);
    } else {
      switch (sort) {
        case StatSort.most:
          list.sort((a, b) {
            final c = _countFor(b).compareTo(_countFor(a));
            return c != 0
                ? c
                : (a['name'] as String).compareTo(b['name'] as String);
          });
        case StatSort.least:
          list.sort((a, b) {
            final c = _countFor(a).compareTo(_countFor(b));
            return c != 0
                ? c
                : (a['name'] as String).compareTo(b['name'] as String);
          });
        case StatSort.name:
          list.sort(compareStaff);
      }
    }
    final total = list.fold<int>(0, (s, x) => s + _countFor(x));
    final maxC = list.fold<int>(
      0,
      (s, x) => _countFor(x) > s ? _countFor(x) : s,
    );

    return Scaffold(
      appBar: loading && !hasLoaded
          ? null
          : AppBar(
              title: const Text('ស្ថិតិការទៅបុណ្យ'),
              actions: [
                PopupMenuButton<String>(
                  position: PopupMenuPosition.under,
                  offset: const Offset(-12, 8),
                  menuPadding: const EdgeInsets.symmetric(
                    vertical: 0,
                    horizontal: 0,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  tooltip: 'ត្រងតាមតួនាទី',
                  icon: const Icon(Icons.filter_list),
                  onSelected: (value) =>
                      setState(() => roleFilter = value.isEmpty ? null : value),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      height: 44,
                      value: '',
                      child: _roleFilterMenuItem(
                        label: 'ទាំងអស់',
                        count: _roleFilterCount(null),
                        selected: roleFilter == null,
                      ),
                    ),
                    for (final role in filterRoles)
                      PopupMenuItem(
                        height: 44,
                        padding: const EdgeInsets.only(left: 12, right: 12),
                        value: role,
                        child: _roleFilterMenuItem(
                          label: _roleFilterName(role),
                          count: _roleFilterCount(role),
                          selected: roleFilter == role,
                        ),
                      ),
                    const PopupMenuDivider(
                      height: 8,
                      indent: 12,
                      endIndent: 12,
                    ),
                    PopupMenuItem(
                      height: 44,
                      padding: const EdgeInsets.only(left: 12, right: 12),
                      value: _vassaFilter,
                      child: _roleFilterMenuItem(
                        label: 'វស្សា',
                        count: _roleFilterCount(_vassaFilter),
                        selected: roleFilter == _vassaFilter,
                      ),
                    ),
                  ],
                ),
                IconTheme(
                  data: const IconThemeData(size: 20),
                  child: PopupMenuButton<String>(
                    tooltip: 'បង្ហាញ/លាក់តាមឈ្មោះបុណ្យ',
                    icon: const Icon(Icons.more_vert),
                    iconSize: 24,
                    position: PopupMenuPosition.under,
                    offset: const Offset(-12, 8),
                    menuPadding: const EdgeInsets.symmetric(vertical: 0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    clipBehavior: Clip.antiAlias,
                    onSelected: _toggleFestivalVisibility,
                    itemBuilder: (context) {
                      final history = context.read<AppState>().history;
                      final titles = _festivalTitles(history);
                      final dateRange = range;
                      final countsByTitle = <String, int>{};
                      for (final record in history) {
                        if (_historyForRange(record, dateRange) == null) {
                          continue;
                        }
                        final title = (record['title'] ?? '').toString().trim();
                        if (title.isNotEmpty) {
                          countsByTitle[title] =
                              (countsByTitle[title] ?? 0) + 1;
                        }
                      }
                      return <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          height: 44,
                          padding: const EdgeInsets.only(left: 12),
                          enabled: false,
                          child: Text(
                            'បង្ហាញ/លាក់តាមឈ្មោះបុណ្យ',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const PopupMenuDivider(
                          height: 8,
                          indent: 12,
                          endIndent: 12,
                        ),
                        if (titles.isEmpty)
                          const PopupMenuItem<String>(
                            height: 44,
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            enabled: false,
                            child: Text('មិនទាន់មានឈ្មោះបុណ្យក្នុងប្រវត្តិ'),
                          )
                        else
                          for (final title in titles)
                            PopupMenuItem<String>(
                              value: title,
                              height: 50,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 2,
                              ),
                              child: Semantics(
                                checked: !_hiddenFestivalTitles.contains(title),
                                child: Row(
                                  children: [
                                    if (!_hiddenFestivalTitles.contains(title))
                                      Icon(
                                        Icons.check_circle,
                                        size: 20,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      )
                                    else
                                      Icon(
                                        Icons.circle_outlined,
                                        size: 20,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(title)),
                                    Text(
                                      '(${kh(countsByTitle[title] ?? 0)})',
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ];
                    },
                  ),
                ),
              ],
            ),
      body: loading && !hasLoaded
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SegmentedButton<StatPeriod>(
                                  style: SegmentedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    side: BorderSide(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.outlineVariant,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  segments: const [
                                    ButtonSegment(
                                      value: StatPeriod.day,
                                      label: Text(
                                        'ប្រចាំថ្ងៃ',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                      icon: Icon(
                                        Icons.calendar_view_day_outlined,
                                      ),
                                    ),
                                    ButtonSegment(
                                      value: StatPeriod.month,
                                      label: Text(
                                        'ប្រចាំខែ',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                      icon: Icon(Icons.calendar_month_outlined),
                                    ),
                                    ButtonSegment(
                                      value: StatPeriod.year,
                                      label: Text(
                                        'ប្រចាំឆ្នាំ',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                      icon: Icon(Icons.event_outlined),
                                    ),
                                    ButtonSegment(
                                      value: StatPeriod.all,
                                      label: Text(
                                        'ទាំងអស់',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                      icon: Icon(Icons.all_inclusive),
                                    ),
                                  ],
                                  selected: {period},
                                  onSelectionChanged: (v) {
                                    period = v.first;
                                    _load();
                                  },
                                ),
                              ),
                            ),
                            if (period == StatPeriod.all)
                              SizedBox(
                                height: 48,
                                child: Center(
                                  child: Text(
                                    label,
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                              )
                            else
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    onPressed: () => _shift(-1),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final d = await showDatePicker(
                                        context: context,
                                        initialDate: anchor,
                                        firstDate: DateTime(2024),
                                        lastDate: DateTime(2100),
                                      );
                                      if (d != null) {
                                        anchor = d;
                                        _load();
                                      }
                                    },
                                    child: Text(
                                      label,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    onPressed: () => _shift(1),
                                  ),
                                ],
                              ),
                            Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    Column(
                                      children: [
                                        Text(
                                          kh(taskCount),
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const Text('ចំនួនបុណ្យ (សរុប)'),
                                      ],
                                    ),
                                    Column(
                                      children: [
                                        Text(
                                          kh(total),
                                          style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const Text('ចំនួនអ្នកទៅបុណ្យ (សរុប)'),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Card(
                              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: SizedBox(
                                  height: 240,
                                  child: SfCartesianChart(
                                    title: ChartTitle(
                                      text: 'និន្នាការចំនួនបុណ្យ',
                                    ),
                                    tooltipBehavior: TooltipBehavior(
                                      enable: true,
                                    ),
                                    primaryXAxis: DateTimeAxis(
                                      dateFormat: DateFormat(switch (period) {
                                        StatPeriod.day => 'HH:mm',
                                        StatPeriod.month => 'd/M',
                                        StatPeriod.year => 'MMM',
                                        StatPeriod.all => 'MM/yy',
                                      }),
                                      intervalType: switch (period) {
                                        StatPeriod.day =>
                                          DateTimeIntervalType.hours,
                                        StatPeriod.month =>
                                          DateTimeIntervalType.days,
                                        StatPeriod.year ||
                                        StatPeriod.all =>
                                          DateTimeIntervalType.months,
                                      },
                                      interval: switch (period) {
                                        StatPeriod.day => 3,
                                        StatPeriod.month => 5,
                                        StatPeriod.year => 2,
                                        StatPeriod.all => null,
                                      },
                                    ),
                                    primaryYAxis: NumericAxis(minimum: 0),
                                    series: <SplineAreaSeries<_ChartPoint,
                                        DateTime>>[
                                      SplineAreaSeries<_ChartPoint, DateTime>(
                                        dataSource: chartData,
                                        xValueMapper: (point, _) => point.date,
                                        yValueMapper: (point, _) => point.count,
                                        name: 'ចំនួនបុណ្យ',
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.25),
                                        borderColor: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        borderWidth: 2,
                                        markerSettings: const MarkerSettings(
                                          isVisible: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 48,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                children: [
                                  for (final e in {
                                    StatSort.most: 'ច្រើនជាងគេ',
                                    StatSort.least: 'តិចជាងគេ',
                                    StatSort.name: 'តាមតួនាទី',
                                  }.entries)
                                    Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: ChoiceChip(
                                        label: Text(e.value),
                                        selected: sort == e.key,
                                        onSelected: (_) =>
                                            setState(() => sort = e.key),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: 48,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                children: [
                                  for (final entry
                                      in <(StatParticipation, String)>[
                                    (StatParticipation.all, 'ទាំងអស់'),
                                    (StatParticipation.direct, 'ផ្ទាល់'),
                                    (
                                      StatParticipation.indirect,
                                      'មិនផ្ទាល់',
                                    ),
                                    (StatParticipation.sermon, 'ទេសនា'),
                                    (
                                      StatParticipation.precepts,
                                      'ប្រទានសីល',
                                    ),
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: ChoiceChip(
                                        label: Text(entry.$2),
                                        selected:
                                            participationFilter == entry.$1,
                                        onSelected: (_) => setState(
                                          () => participationFilter = entry.$1,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (loading && !hasLoaded)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(),
                              )
                            else if (_loadError != null)
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'មិនអាចផ្ទុកស្ថិតិបានទេ៖ $_loadError',
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              )
                            else if (list.isEmpty)
                              const Center(child: Text('គ្មានទិន្នន័យ'))
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: list.length,
                                itemBuilder: (_, i) {
                                  final x = list[i];
                                  final c = _countFor(x);
                                  final isTop = roleFilter != _vassaFilter &&
                                      sort == StatSort.most &&
                                      i == 0 &&
                                      c > 0;
                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: staffAvatarColor(
                                        x['id'] as int,
                                      ),
                                      foregroundColor: Colors.white,
                                      child: isTop
                                          ? Icon(
                                              Icons.emoji_events,
                                              color: Colors.white,
                                            )
                                          : Text(
                                              kh(i + 1),
                                              style: const TextStyle(
                                                fontSize: 14,
                                              ),
                                            ),
                                    ),
                                    title: Text(
                                      formatStaffName(x),
                                      style: const TextStyle(
                                        color: Colors.black87,
                                        fontSize: 14,
                                      ),
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: LinearProgressIndicator(
                                        value: maxC == 0 ? 0 : c / maxC,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    trailing: Text(
                                      '${kh(c)} ដង',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    onTap: () => _showDetail(x),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (loading)
                  const Positioned(
                    left: 12,
                    right: 12,
                    child: SizedBox(
                      height: 4,
                      child: LinearProgressIndicator(
                        borderRadius: BorderRadius.all(Radius.circular(4)),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
