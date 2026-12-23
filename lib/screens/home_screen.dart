// អេក្រង់ដើម: ប្រវត្តិការចាត់តាំង
import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/assignment_timeline_status.dart';
import '../core/khmer.dart';
import '../core/khmer_lunar_data.dart';
import '../core/relative_time.dart';
import '../core/template_schedule.dart';
import '../data/db.dart';
import '../state/app_state.dart';
import 'history_actions.dart';
import 'history_detail_screen.dart';
import 'app_settings_screen.dart';
import 'about_screen.dart';
import 'documentation_screen.dart';
import 'manage_screen.dart';
import 'notification_inbox_screen.dart';
import 'notification_settings_screen.dart';
import '../services/notification_service.dart';
import '../widgets/dialogs.dart';
import '../widgets/assignment_status_filter_bar.dart';
import '../widgets/reminder_preset_picker.dart';
import 'stats_screen.dart';
import 'templates_screen.dart';

enum _HistoryAction { edit, delete, copy, select, reminder }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final PageController _filterController = PageController();
  final Set<int> _selectedHistoryIds = {};
  int _selectedFilter = 0;
  bool _historySelectionMode = false;
  Timer? _timer;
  Timer? _clockTimer;
  final ValueNotifier<DateTime> _clock = ValueNotifier(DateTime.now());

  @override
  void initState() {
    super.initState();
    // ពិនិត្យម្តងទៀតរាល់ ៣០ វិនាទី ដើម្បីឱ្យ Icon កែ/លុប បាត់ពេលផុតម៉ោង
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      unawaited(NotificationService.instance.reconcileDueNotifications());
      if (mounted) setState(() {});
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _clock.value = DateTime.now();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clockTimer?.cancel();
    _clock.dispose();
    _filterController.dispose();
    super.dispose();
  }

  void _toggleHistorySelection(Map<String, dynamic> history) {
    final id = history['id'] as int;
    setState(() {
      _historySelectionMode = true;
      if (!_selectedHistoryIds.add(id)) _selectedHistoryIds.remove(id);
    });
  }

  void _cancelHistorySelection() {
    setState(() {
      _historySelectionMode = false;
      _selectedHistoryIds.clear();
    });
  }

  Future<void> _showHistoryActions(
    AppState state,
    Map<String, dynamic> history,
  ) async {
    final action = await showModalBottomSheet<_HistoryAction>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                (history['title'] ?? '').toString(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (!historyEnded(history))
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('កែប្រែ'),
                onTap: () => Navigator.pop(sheetContext, _HistoryAction.edit),
              ),
            if (!historyEnded(history))
              ListTile(
                leading: const Icon(Icons.alarm),
                title: const Text('កំណត់ការរំលឹក'),
                onTap: () =>
                    Navigator.pop(sheetContext, _HistoryAction.reminder),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('លុប'),
              onTap: () => Navigator.pop(sheetContext, _HistoryAction.delete),
            ),
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: const Text('ចម្លងសារ'),
              onTap: () => Navigator.pop(sheetContext, _HistoryAction.copy),
            ),
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text('ជ្រើសរើស'),
              onTap: () => Navigator.pop(sheetContext, _HistoryAction.select),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    switch (action) {
      case _HistoryAction.edit:
        await editHistory(context, state, history);
      case _HistoryAction.delete:
        await deleteHistoryConfirm(context, state, history);
      case _HistoryAction.copy:
        copyHistory(context, history);
      case _HistoryAction.select:
        _toggleHistorySelection(history);
      case _HistoryAction.reminder:
        await _setHistoryReminder(state, history);
    }
  }

  Future<void> _setHistoryReminder(
    AppState state,
    Map<String, dynamic> history,
  ) async {
    final id = history['id'];
    final date = DateTime.tryParse((history['task_date'] ?? '').toString());
    final startMinute = history['start_min'];
    if (id is! int ||
        date == null ||
        startMinute is! int ||
        startMinute < 0 ||
        startMinute >= 24 * 60) {
      showSnack(context, 'សូមកំណត់ថ្ងៃ និងម៉ោងចាប់ផ្ដើមកម្មវិធីជាមុនសិន');
      return;
    }

    final sessions = templateSessionsFromRecord(history);
    final now = DateTime.now();
    final eventTimes =
        (sessions.isEmpty
                ? [
                    DateTime(
                      date.year,
                      date.month,
                      date.day,
                    ).add(Duration(minutes: startMinute)),
                  ]
                : [
                    for (final session in sessions)
                      DateTime(
                        session.date.year,
                        session.date.month,
                        session.date.day,
                        session.start.hour,
                        session.start.minute,
                      ),
                  ])
            .where((eventAt) => eventAt.isAfter(now))
            .toList();
    if (eventTimes.isEmpty) {
      showSnack(context, 'កម្មវិធីបានចាប់ផ្ដើមហើយ មិនអាចកំណត់ការរំលឹកបានទេ');
      return;
    }

    final selectedId = await showReminderPresetPicker(
      context,
      selectedId: history['reminder_preset_id']?.toString(),
      allowDefault: true,
    );
    if (!mounted || selectedId == null) return;

    final reminderId = selectedId == useGlobalReminderSetting
        ? null
        : selectedId;
    if (reminderId != null) {
      final presets = await NotificationService.instance.loadReminderPresets();
      if (!mounted) return;
      final preset = presets.where((item) => item.id == reminderId).firstOrNull;
      if (preset == null) {
        showSnack(context, 'រកមិនឃើញការកំណត់រំលឹកនេះទេ');
        return;
      }
      if (eventTimes.any(
        (eventAt) => !preset.scheduledAt(eventAt).isBefore(eventAt),
      )) {
        showSnack(context, 'ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី');
        return;
      }
    }

    await Db.update('task_history', id, {'reminder_preset_id': reminderId});
    await state.load();
    await NotificationService.instance.rescheduleAll();
    if (mounted) showSnack(context, 'បានកំណត់ការរំលឹករួចរាល់ ✔');
  }

  Future<void> _deleteSelectedHistory(AppState state) async {
    final ids = Set<int>.of(_selectedHistoryIds);
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('លុប ${kh(ids.length)} ប្រវត្តិដែលបានជ្រើសរើស?'),
        content: const Text(
          'ប្រវត្តិ និងព័ត៌មានពាក់ព័ន្ធនឹងត្រូវលុបចេញពីប្រវត្តិ និងស្ថិតិ។',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('បោះបង់'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('លុប'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final database = await Db.instance;
    await database.transaction((transaction) async {
      for (final id in ids) {
        await transaction.delete(
          'schedule_sessions',
          where: 'owner_type = ? AND owner_id = ?',
          whereArgs: ['history', id],
        );
        await transaction.delete(
          'task_staff',
          where: 'history_id = ?',
          whereArgs: [id],
        );
        await transaction.delete(
          'task_preachers',
          where: 'history_id = ?',
          whereArgs: [id],
        );
        await transaction.delete(
          'task_precept_givers',
          where: 'history_id = ?',
          whereArgs: [id],
        );
        await transaction.delete(
          'task_history',
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
    if (mounted) _cancelHistorySelection();
    await state.load();
    await NotificationService.instance.rescheduleAll();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final theme = Theme.of(context);
    final now = DateTime.now();
    final statuses = s.history
        .map((item) => assignmentTimelineStatus(item, now: now))
        .toList();
    final counts = <AssignmentTimelineStatus, int>{
      for (final status in AssignmentTimelineStatus.values)
        status: statuses.where((item) => item == status).length,
    };

    Widget drawerItem({
      required IconData icon,
      required String title,
      String? subtitle,
      required VoidCallback onTap,
    }) {
      final borderRadius = BorderRadius.circular(12);
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F6F9),
          borderRadius: borderRadius,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(color: Color(0xFF757575)),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: const TextStyle(color: Color(0xFF757575)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Color(0xFF757575),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      endDrawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.tertiary,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    child: Icon(
                      Icons.person,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ប្រើប្រាស់ Offline',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            drawerItem(
              icon: Icons.notifications_outlined,
              title: 'ការជូនដំណឹង',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationSettingsScreen(),
                  ),
                );
              },
            ),
            drawerItem(
              icon: Icons.palette_outlined,
              title: 'ការកំណត់',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AppSettingsScreen()),
                );
              },
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F6F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(
                    Icons.manage_accounts_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('គ្រប់គ្រងទិន្នន័យ'),
                  children: [
                    for (final category in ManageCategory.values)
                      ListTile(
                        contentPadding: const EdgeInsets.only(
                          left: 56,
                          right: 16,
                        ),
                        leading: Icon(
                          category.icon,
                          color: theme.colorScheme.primary,
                          size: 20,
                        ),
                        title: Text('គ្រប់គ្រង${category.title}'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ManageCategoryScreen(category: category),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
            drawerItem(
              icon: Icons.menu_book_outlined,
              title: 'របៀបប្រើប្រាស់',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DocumentationScreen(),
                  ),
                );
              },
            ),
            drawerItem(
              icon: Icons.info_outline,
              title: 'អំពីយើង',
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutScreen()),
                );
              },
            ),
          ],
        ),
      ),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: false,
        leading: _historySelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'បោះបង់ការជ្រើសរើស',
                onPressed: _cancelHistorySelection,
              )
            : null,
        // leading: Padding(
        //   padding: const EdgeInsets.all(8),
        //   child: Image.asset(
        //     'assets/icons/icon.png',
        //   ),
        // ),
        title: Text(
          _historySelectionMode
              ? 'បានជ្រើសរើស (${kh(_selectedHistoryIds.length)})'
              : 'ប្រវត្តិការទៅបុណ្យ',
        ),
        actions: _historySelectionMode
            ? [
                if (_selectedHistoryIds.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'លុបប្រវត្តិដែលបានជ្រើសរើស',
                    onPressed: () => _deleteSelectedHistory(s),
                  ),
              ]
            : [
                IconButton(
                  icon: const Icon(Icons.bookmark_add_outlined),
                  tooltip: 'មើល និងបង្កើតគំរូបុណ្យ',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TemplatesScreen()),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.bar_chart),
                  tooltip: 'ស្ថិតិ',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const StatsScreen()),
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: NotificationService.instance.inboxCount,
                  builder: (context, count, _) => IconButton(
                    tooltip: 'Notification Alert',
                    icon: Badge(
                      isLabelVisible: count > 0,
                      label: Text(count > 99 ? '99+' : '$count'),
                      child: const Icon(Icons.notifications_outlined),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationInboxScreen(),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.menu),
                  tooltip: 'បើក Sidebar menu',
                  onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                ),
              ],
      ),
      body: Column(
        children: [
          AssignmentStatusFilterBar(
            selectedIndex: _selectedFilter,
            counts: counts,
            totalCount: s.history.length,
            onSelected: (index) {
              setState(() => _selectedFilter = index);
              _filterController.animateToPage(
                index,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
              );
            },
          ),
          Expanded(
            child: PageView.builder(
              controller: _filterController,
              itemCount: AssignmentStatusFilterBar.filters.length,
              onPageChanged: (index) => setState(() => _selectedFilter = index),
              itemBuilder: (context, index) {
                final selectedStatus = AssignmentStatusFilterBar.filters[index];
                final filteredHistory =
                    [
                      for (var i = 0; i < s.history.length; i++)
                        if (selectedStatus == null ||
                            statuses[i] == selectedStatus)
                          (
                            history: s.history[i],
                            assignedAt: historyDate(s.history[i]),
                            createdAt: DateTime.tryParse(
                              (s.history[i]['created_at'] ?? '').toString(),
                            )?.toLocal(),
                            originalIndex: i,
                          ),
                    ]..sort((a, b) {
                      final aDate = a.assignedAt;
                      final bDate = b.assignedAt;
                      if (aDate == null && bDate != null) return 1;
                      if (aDate != null && bDate == null) return -1;
                      if (aDate != null && bDate != null) {
                        final year = bDate.year.compareTo(aDate.year);
                        if (year != 0) return year;
                        final month = bDate.month.compareTo(aDate.month);
                        if (month != 0) return month;
                      }
                      final aCreated = a.createdAt;
                      final bCreated = b.createdAt;
                      if (aCreated == null && bCreated != null) return 1;
                      if (aCreated != null && bCreated == null) return -1;
                      final comparison = aCreated == null
                          ? 0
                          : bCreated!.compareTo(aCreated);
                      return comparison != 0
                          ? comparison
                          : a.originalIndex.compareTo(b.originalIndex);
                    });
                final monthCounts = <(int, int), int>{};
                for (final entry in filteredHistory) {
                  final date = entry.assignedAt;
                  if (date == null) continue;
                  monthCounts.update(
                    (date.year, date.month),
                    (count) => count + 1,
                    ifAbsent: () => 1,
                  );
                }
                return filteredHistory.isEmpty
                    ? Center(
                        child: Text(
                          s.history.isEmpty
                              ? 'មិនទាន់មានប្រវត្តិ ចុច «ចាត់ទៅបុណ្យថ្មី» ដើម្បីចាប់ផ្តើម'
                              : 'មិនមានប្រតិបត្តិការក្នុងស្ថានភាព «${AssignmentStatusFilterBar.labels[index]}» ទេ។',
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(top: 8, bottom: 88),
                        itemCount: filteredHistory.length,
                        separatorBuilder: (context, i) {
                          final current = filteredHistory[i].assignedAt;
                          final next = filteredHistory[i + 1].assignedAt;
                          if (current == null && next == null ||
                              current != null &&
                                  next != null &&
                                  current.year == next.year &&
                                  current.month == next.month) {
                            return const SizedBox.shrink();
                          }
                          final label = next == null
                              ? 'មិនមានថ្ងៃបុណ្យ'
                              : '${kSolarMonthNames[next.month - 1]}, ${kh(next.year)} '
                                    '(${kh(monthCounts[(next.year, next.month)]!)} បុណ្យ)';
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                const Expanded(child: Divider()),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Text(
                                    label,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                                const Expanded(child: Divider()),
                              ],
                            ),
                          );
                        },
                        itemBuilder: (_, i) {
                          final h = filteredHistory[i].history;
                          final id = h['id'] as int;
                          final selected = _selectedHistoryIds.contains(id);
                          final ended = historyEnded(h);
                          final assignedAt = filteredHistory[i].assignedAt;
                          final date = assignedAt == null
                              ? ''
                              : khDate(assignedAt);
                          final time = historyStartTimeText(h);
                          final dateAndTime = [
                            if (date.isNotEmpty) date,
                            if (time.isNotEmpty) time,
                          ].join(' • ');
                          final names = (h['staff_names'] ?? '').toString();
                          final count = names.isEmpty
                              ? 0
                              : names.split(', ').length;
                          final createdAt = filteredHistory[i].createdAt;
                          final colors = Theme.of(context).colorScheme;
                          final borderRadius = BorderRadius.circular(12);
                          const timeButtonRadius = BorderRadius.all(
                            Radius.circular(8),
                          );
                          return Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? colors.primaryContainer
                                  : ended
                                  ? Colors.white
                                  : Color.lerp(
                                      Colors.white,
                                      colors.primaryContainer,
                                      0.45,
                                    ),
                              borderRadius: borderRadius,
                            ),
                            child: Material(
                              color: Colors.transparent,
                              borderRadius: borderRadius,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: borderRadius,
                                ),
                                leading: _historySelectionMode
                                    ? Checkbox(
                                        value: selected,
                                        shape: const CircleBorder(),
                                        activeColor: colors.primary,
                                        side: BorderSide(color: colors.primary),
                                        onChanged: (_) =>
                                            _toggleHistorySelection(h),
                                      )
                                    : Icon(
                                        ended
                                            ? Icons.check_circle_outline_rounded
                                            : Icons.schedule,
                                        color: colors.primary.withValues(
                                          alpha: 1,
                                        ),
                                      ),
                                title: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${h['title']}  •  ${kh(count)} អង្គ',
                                      ),
                                    ),
                                    if (createdAt != null) ...[
                                      const SizedBox(width: 8),
                                      PopupMenuButton<void>(
                                        tooltip: '',
                                        position: PopupMenuPosition.under,
                                        borderRadius: timeButtonRadius,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: timeButtonRadius,
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        menuPadding: const EdgeInsets.symmetric(
                                          vertical: 0,
                                          horizontal: 0,
                                        ),
                                        itemBuilder: (context) => [
                                          PopupMenuItem<void>(
                                            child: Text(
                                              DateFormat(
                                                'MM/dd/yyyy, h:mm a',
                                                'en_US',
                                              ).format(createdAt),
                                            ),
                                          ),
                                        ],
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.primary.withValues(
                                              alpha: 0.08,
                                            ),
                                            borderRadius: timeButtonRadius,
                                          ),
                                          child:
                                              ValueListenableBuilder<DateTime>(
                                                valueListenable: _clock,
                                                builder: (context, now, _) =>
                                                    Text(
                                                      formatRelativeTime(
                                                        createdAt,
                                                        now,
                                                      ),
                                                      style: Theme.of(
                                                        context,
                                                      ).textTheme.bodySmall,
                                                    ),
                                              ),
                                        ),
                                      ),
                                      SizedBox(width: 2),
                                    ],
                                  ],
                                ),
                                subtitle: Text(
                                  [
                                    if (dateAndTime.isNotEmpty) dateAndTime,
                                    if ((h['place'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      'ទីតាំង៖ ${h['place']}',
                                    if ((h['leader'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      'អាចារ្យ ៖ ${h['leader']}',
                                    if (names.isNotEmpty) 'ព្រះសង្ឃ ៖ $names',
                                  ].join('\n'),
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                isThreeLine: true,
                                onTap: _historySelectionMode
                                    ? () => _toggleHistorySelection(h)
                                    : () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              HistoryDetailScreen(id: id),
                                        ),
                                      ),
                                onLongPress: _historySelectionMode
                                    ? () => _toggleHistorySelection(h)
                                    : () => _showHistoryActions(s, h),
                              ),
                            ),
                          );
                        },
                      );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _historySelectionMode
          ? null
          : FloatingActionButton(
              tooltip: 'ចាត់ទៅបុណ្យថ្មី',
              shape: const CircleBorder(),
              child: const Icon(Icons.add),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TemplatesScreen()),
              ),
            ),
    );
  }
}
