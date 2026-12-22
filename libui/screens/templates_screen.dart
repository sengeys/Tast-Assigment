// អេក្រង់គំរូការងារ និងអេក្រង់បង្កើត/កែគំរូ
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/khmer.dart';
import '../core/template_schedule.dart';
import '../widgets/app_dropdown_button_form_field.dart';
import '../widgets/app_text_field.dart';
import '../core/access_control.dart';
import '../core/roles.dart';
import '../core/statuses.dart';
import '../data/db.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../widgets/dialogs.dart';
import '../widgets/reminder_preset_picker.dart';
import 'details_screen.dart';

enum TemplateFilter { temporary, permanent, archived }

enum _TemplateCreationChoice { blank }

enum _TemplateAction { use, edit, reminder, delete, select }

// ---------------- 1. Templates (គំរូការងារ) ----------------
List<String> roleOptionsOf(AppState s) =>
    [...roleOrder, ...s.roles.where((x) => !roleOrder.contains(x))];

List<Map<String, dynamic>> _newestFirstTemplates(
  Iterable<Map<String, dynamic>> templates,
) =>
    templates.toList()
      ..sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  TemplateFilter filter = TemplateFilter.temporary;
  final PageController _filterController = PageController();
  final Set<int> _selectedTemplateIds = {};
  bool _selectionMode = false;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  void _selectFilter(TemplateFilter selectedFilter) {
    if (filter != selectedFilter) {
      setState(() => filter = selectedFilter);
    }

    final index = TemplateFilter.values.indexOf(selectedFilter);
    if (_filterController.hasClients && _filterController.page != index) {
      _filterController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  void _toggleTemplateSelection(Map<String, dynamic> template) {
    final id = template['id'] as int;
    setState(() {
      _selectionMode = true;
      if (!_selectedTemplateIds.add(id)) _selectedTemplateIds.remove(id);
    });
  }

  void _cancelSelection() {
    setState(() {
      _selectionMode = false;
      _selectedTemplateIds.clear();
    });
  }

  void _useTemplate(AppState state, Map<String, dynamic> template) {
    state.startFromTemplate(template);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DetailsScreen()),
    );
  }

  void _editTemplate(Map<String, dynamic> template) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TemplateEditScreen(template: template),
      ),
    );
  }

  Future<void> _showTemplateActions(
    AppState state,
    Map<String, dynamic> template,
  ) async {
    final archived = template['archived'] == 1;
    final canDelete = state.authorization.role.allows(AppPermission.delete);
    final action = await showModalBottomSheet<_TemplateAction>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                (template['title'] ?? '').toString(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (!archived)
              ListTile(
                leading: const Icon(Icons.play_arrow),
                title: const Text('ប្រើគំរូ'),
                onTap: () => Navigator.pop(sheetContext, _TemplateAction.use),
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('កែគំរូ'),
              onTap: () => Navigator.pop(sheetContext, _TemplateAction.edit),
            ),
            ListTile(
              leading: const Icon(Icons.alarm),
              title: const Text('កំណត់ការរំលឹក'),
              onTap: () =>
                  Navigator.pop(sheetContext, _TemplateAction.reminder),
            ),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('លុបគំរូ'),
                onTap: () =>
                    Navigator.pop(sheetContext, _TemplateAction.delete),
              ),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.checklist),
                title: const Text('ជ្រើសរើស'),
                onTap: () =>
                    Navigator.pop(sheetContext, _TemplateAction.select),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    switch (action) {
      case _TemplateAction.use:
        _useTemplate(state, template);
      case _TemplateAction.edit:
        _editTemplate(template);
      case _TemplateAction.reminder:
        await _setTemplateReminder(state, template);
      case _TemplateAction.delete:
        await _deleteTemplates(state, {template['id'] as int},
            templateTitle: (template['title'] ?? '').toString());
      case _TemplateAction.select:
        _toggleTemplateSelection(template);
    }
  }

  Future<void> _setTemplateReminder(
    AppState state,
    Map<String, dynamic> template,
  ) async {
    final id = template['id'] as int;
    final selectedId = await showReminderPresetPicker(
      context,
      selectedId: (template['reminder_preset_id'] ?? 'evening').toString(),
    );
    if (!mounted || selectedId == null) return;

    final date = DateTime.tryParse((template['task_date'] ?? '').toString());
    final start = (template['start_time'] ?? '').toString().split(':');
    final startHour = start.length == 2 ? int.tryParse(start[0]) : null;
    final startMinute = start.length == 2 ? int.tryParse(start[1]) : null;
    final preset = (await NotificationService.instance.loadReminderPresets())
        .where((item) => item.id == selectedId)
        .firstOrNull;
    if (!mounted) return;
    if (date != null &&
        startHour != null &&
        startMinute != null &&
        preset != null) {
      final eventAt =
          DateTime(date.year, date.month, date.day, startHour, startMinute);
      if (!preset.scheduledAt(eventAt).isBefore(eventAt)) {
        showSnack(context, 'ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី');
        return;
      }
    }

    await Db.update('templates', id, {'reminder_preset_id': selectedId});
    await state.load();
    await NotificationService.instance.rescheduleAll();
  }

  Future<void> _deleteTemplates(
    AppState state,
    Set<int> ids, {
    String? templateTitle,
  }) async {
    if (!state.authorization.role.allows(AppPermission.delete)) {
      return;
    }
    if (ids.isEmpty) return;
    final title = templateTitle == null
        ? 'លុប ${kh(ids.length)} គំរូដែលបានជ្រើសរើស?'
        : 'លុបគំរូ "$templateTitle" ?';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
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

    await Db.deleteMany('templates', ids);
    if (mounted) _cancelSelection();
    await state.load();
    await NotificationService.instance.rescheduleAll();
  }

  String _templateSubtitle(
    AppState state,
    Map<String, dynamic> template,
  ) {
    String? leaderName;
    for (final leader in state.leaders) {
      if (leader['id'] == template['leader_id']) {
        leaderName = (leader['name'] ?? '').toString().trim();
        break;
      }
    }

    final details = <String>[
      if (leaderName != null && leaderName.isNotEmpty) 'អាចារ្យ: $leaderName',
      if ((template['place'] ?? '').toString().trim().isNotEmpty)
        'ទីតាំង: ${template['place']}',
      if ((template['note'] ?? '').toString().trim().isNotEmpty)
        'បញ្ជាក់: ${template['note']}',
    ];
    return details.isEmpty
        ? 'មិនទាន់មានព័ត៌មានគ្រប់គ្រាន់'
        : details.join(' • ');
  }

  Future<void> _createTemplate(AppState state) async {
    final permanentTemplates = _newestFirstTemplates(
      state.templates.where((template) =>
          template['is_temporary'] != 1 && template['archived'] != 1),
    );
    Widget pickerTile({
      required IconData icon,
      required String title,
      String? subtitle,
      VoidCallback? onTap,
      bool showArrow = true,
    }) {
      final borderRadius = BorderRadius.circular(12);
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F6F9),
          borderRadius: borderRadius,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
            leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
            title: Text(
              title,
              style: const TextStyle(color: Color(0xFF757575)),
            ),
            subtitle: subtitle == null
                ? null
                : Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
            trailing: showArrow
                ? const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Color(0xFF757575),
                  )
                : null,
            onTap: onTap,
          ),
        ),
      );
    }

    final selection = await showDialog<Object>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('បង្កើតគំរូថ្មី'),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: ListView(
            shrinkWrap: true,
            children: [
              if (permanentTemplates.isEmpty)
                pickerTile(
                  icon: Icons.assignment_outlined,
                  title: 'មិនទាន់មានគំរូអចិន្ត្រៃយ៍',
                  onTap: null,
                  showArrow: false,
                )
              else
                for (final template in permanentTemplates)
                  pickerTile(
                    icon: Icons.copy_outlined,
                    title: (template['title'] ?? '').toString(),
                    subtitle: _templateSubtitle(state, template),
                    onTap: () => Navigator.pop(dialogContext, template),
                  ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('បិទ'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(
              dialogContext,
              _TemplateCreationChoice.blank,
            ),
            icon: const Icon(Icons.add),
            label: const Text('បង្កើតថ្មីសុទ្ធ'),
          ),
        ],
      ),
    );
    if (!mounted || selection == null) return;

    final Widget templateScreen;
    if (selection == _TemplateCreationChoice.blank) {
      templateScreen = const TemplateEditScreen();
    } else if (selection is Map<String, dynamic>) {
      templateScreen = TemplateEditScreen(copyFrom: selection);
    } else {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => templateScreen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final canDelete = s.authorization.role.allows(AppPermission.delete);
    final temporaryTemplateCount = s.templates
        .where((template) =>
            template['is_temporary'] == 1 && template['archived'] != 1)
        .length;
    String leaderOf(Object? id) {
      for (final l in s.leaders) {
        if (l['id'] == id) return l['name'] as String;
      }
      return '';
    }

    return Scaffold(
      appBar: AppBar(
        leading: _selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'បោះបង់ការជ្រើសរើស',
                onPressed: _cancelSelection,
              )
            : null,
        title: Text(
          _selectionMode
              ? 'បានជ្រើសរើស (${kh(_selectedTemplateIds.length)})'
              : 'គំរូព្រះសង្ឃទៅបុណ្យ',
        ),
        actions: [
          if (canDelete && _selectionMode && _selectedTemplateIds.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'លុបគំរូដែលបានជ្រើសរើស',
              onPressed: () => _deleteTemplates(
                s,
                Set<int>.of(_selectedTemplateIds),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (!_selectionMode)
            _TemplateFilterBar(
              selectedFilter: filter,
              temporaryCount: temporaryTemplateCount,
              onSelected: _selectFilter,
            ),
          Expanded(
            child: PageView.builder(
              controller: _filterController,
              itemCount: TemplateFilter.values.length,
              physics:
                  _selectionMode ? const NeverScrollableScrollPhysics() : null,
              onPageChanged: (index) {
                final selectedFilter = TemplateFilter.values[index];
                if (filter != selectedFilter) {
                  setState(() => filter = selectedFilter);
                }
              },
              itemBuilder: (context, filterIndex) {
                final pageFilter = TemplateFilter.values[filterIndex];
                final visibleTemplates = _newestFirstTemplates(
                  s.templates.where((template) {
                    final archived = template['archived'] == 1;
                    final temporary = template['is_temporary'] == 1;
                    return switch (pageFilter) {
                      TemplateFilter.temporary => temporary && !archived,
                      TemplateFilter.permanent => !temporary && !archived,
                      TemplateFilter.archived => archived,
                    };
                  }),
                );

                if (visibleTemplates.isEmpty) {
                  return Center(
                    child: Text(
                      switch (pageFilter) {
                        TemplateFilter.temporary =>
                          'មិនទាន់មានគំរូបណ្ដោះអាសន្ន ចុច + ដើម្បីបន្ថែម',
                        TemplateFilter.permanent => 'មិនទាន់មានគំរូអចិន្ត្រៃយ៍',
                        TemplateFilter.archived =>
                          'មិនទាន់មានគំរូដែលបានប្រើរួច',
                      },
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.builder(
                  key: PageStorageKey<TemplateFilter>(pageFilter),
                  padding: const EdgeInsets.only(top: 8, bottom: 88),
                  itemCount: visibleTemplates.length,
                  itemBuilder: (context, index) {
                    final template = visibleTemplates[index];
                    final id = template['id'] as int;
                    final archived = template['archived'] == 1;
                    final selected = _selectedTemplateIds.contains(id);
                    final colors = Theme.of(context).colorScheme;
                    final borderRadius = BorderRadius.circular(12);
                    final startTime = (template['start_time'] ?? '').toString();
                    final endTime = (template['end_time'] ?? '').toString();
                    final leaderName = leaderOf(template['leader_id']);
                    final subtitle = [
                      if (startTime.isNotEmpty || endTime.isNotEmpty)
                        'ម៉ោង ${startTime.isNotEmpty ? startTime : '—'}'
                            '${endTime.isNotEmpty ? ' - $endTime' : ''}',
                      [
                        if (leaderName.isNotEmpty) 'អាចារ្យ: $leaderName',
                        if ((template['place'] ?? '').toString().isNotEmpty)
                          'ទីតាំង: ${template['place']}',
                      ].where((value) => value.isNotEmpty).join(' • '),
                      if ((template['note'] ?? '').toString().isNotEmpty)
                        'បញ្ជាក់: ${template['note']}',
                    ].where((value) => value.isNotEmpty).join('\n');

                    return Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.primaryContainer
                            : archived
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
                          contentPadding: const EdgeInsets.all(12),
                          shape: RoundedRectangleBorder(
                            borderRadius: borderRadius,
                          ),
                          leading: _selectionMode
                              ? Checkbox(
                                  value: selected,
                                  shape: const CircleBorder(),
                                  activeColor: colors.primary,
                                  side: BorderSide(color: colors.primary),
                                  onChanged: (_) =>
                                      _toggleTemplateSelection(template),
                                )
                              : Icon(
                                  archived
                                      ? Icons.archive_outlined
                                      : Icons.assignment,
                                  color: colors.primary.withValues(alpha: 0.60),
                                ),
                          title: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: (template['title'] ?? '').toString(),
                                ),
                                const TextSpan(text: ' • '),
                                TextSpan(
                                  text: template['is_temporary'] == 1
                                      ? 'បណ្ដោះអាសន្ន'
                                      : 'អចិន្ត្រៃយ៍',
                                  style: TextStyle(
                                    color: template['is_temporary'] == 1 &&
                                            !archived
                                        ? Colors.orange.shade800
                                        : null,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          subtitle: Text(
                            subtitle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          onTap: _selectionMode
                              ? () => _toggleTemplateSelection(template)
                              : archived
                                  ? null
                                  : () => _useTemplate(s, template),
                          onLongPress: _selectionMode
                              ? () => _toggleTemplateSelection(template)
                              : () => _showTemplateActions(s, template),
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
      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton(
              tooltip: 'គំរូថ្មី',
              shape: CircleBorder(),
              child: const Icon(Icons.assignment_add),
              onPressed: () => _createTemplate(s),
            ),
    );
  }
}

class _TemplateFilterBar extends StatefulWidget {
  const _TemplateFilterBar({
    required this.selectedFilter,
    required this.temporaryCount,
    required this.onSelected,
  });

  final TemplateFilter selectedFilter;
  final int temporaryCount;
  final ValueChanged<TemplateFilter> onSelected;

  @override
  State<_TemplateFilterBar> createState() => _TemplateFilterBarState();
}

class _TemplateFilterBarState extends State<_TemplateFilterBar> {
  static const _labels = [
    'បណ្ដោះអាសន្ន',
    'អចិន្ត្រៃយ៍',
    'បានប្រើរួច',
  ];
  static const _icons = [
    Icons.event_note_outlined,
    Icons.push_pin_outlined,
    Icons.archive_outlined,
  ];

  final List<GlobalKey> _chipKeys =
      List.generate(TemplateFilter.values.length, (_) => GlobalKey());

  @override
  void didUpdateWidget(covariant _TemplateFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedFilter != widget.selectedFilter) {
      _ensureSelectedChipVisible(widget.selectedFilter.index);
    }
  }

  void _ensureSelectedChipVisible(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final itemContext = _chipKeys[index].currentContext;
      if (itemContext == null) return;
      Scrollable.ensureVisible(
        itemContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = Theme.of(context).colorScheme.surfaceContainerLow;
    const borderRadius = BorderRadius.all(Radius.circular(16));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: borderRadius,
        ),
        child: SizedBox(
          height: 48,
          child: ClipRRect(
            borderRadius: borderRadius,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRect(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        children: [
                          for (var index = 0; index < _labels.length; index++)
                            _buildChip(index),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 0,
                  child: IgnorePointer(
                    child: ColoredBox(color: backgroundColor),
                  ),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 0,
                  child: IgnorePointer(
                    child: ColoredBox(color: backgroundColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChip(int index) {
    final selectedFilter = TemplateFilter.values[index];
    final showCount =
        selectedFilter == TemplateFilter.temporary && widget.temporaryCount > 0;

    return Padding(
      key: _chipKeys[index],
      padding: const EdgeInsets.only(right: 4, left: 4),
      child: ChoiceChip(
        avatar: Icon(_icons[index], size: 18),
        showCheckmark: false,
        side: const BorderSide(style: BorderStyle.none),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: BorderSide.none),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_labels[index]),
            if (showCount) ...[
              Transform.translate(
                offset: const Offset(10, -6),
                child: Badge(
                  label: Text(
                    widget.temporaryCount > 99
                        ? '99+'
                        : '${widget.temporaryCount}',
                  ),
                ),
              ),
            ],
          ],
        ),
        selected: widget.selectedFilter == selectedFilter,
        onSelected: (_) {
          widget.onSelected(selectedFilter);
          _ensureSelectedChipVisible(index);
        },
      ),
    );
  }
}

// ---------------- Template edit / create ----------------
class TemplateEditScreen extends StatefulWidget {
  final Map<String, dynamic>? template;
  final Map<String, dynamic>? copyFrom;
  const TemplateEditScreen({super.key, this.template, this.copyFrom})
      : assert(template == null || copyFrom == null);

  @override
  State<TemplateEditScreen> createState() => _TemplateEditScreenState();
}

class _ScheduleSessionDraft {
  const _ScheduleSessionDraft({
    required this.date,
    required this.isEvening,
    this.start,
    this.end,
  });

  final DateTime date;
  final bool isEvening;
  final TimeOfDay? start;
  final TimeOfDay? end;

  _ScheduleSessionDraft copyWith({
    DateTime? date,
    bool? isEvening,
    TimeOfDay? start,
    TimeOfDay? end,
  }) =>
      _ScheduleSessionDraft(
        date: date ?? this.date,
        isEvening: isEvening ?? this.isEvening,
        start: start ?? this.start,
        end: end ?? this.end,
      );
}

class _TemplateEditScreenState extends State<TemplateEditScreen> {
  late final TextEditingController title;
  late final TextEditingController note;
  String role = '';
  int? leaderId;
  String? place;
  bool isTemporary = true;
  late TemplateScheduleMode scheduleMode;
  late List<_ScheduleSessionDraft> scheduleSessions;
  String? reminderPresetId;
  late final bool _isNewBlankTemplate;
  bool _hasOpenDropdown = false;

  @override
  void initState() {
    super.initState();
    final t = widget.template ?? widget.copyFrom;
    _isNewBlankTemplate = widget.template == null && widget.copyFrom == null;
    isTemporary =
        widget.template == null || widget.template!['is_temporary'] == 1;
    reminderPresetId =
        (t?['reminder_preset_id'] ?? (isTemporary ? 'evening' : null))
            ?.toString();
    title = TextEditingController(text: (t?['title'] ?? '').toString());
    note = TextEditingController(text: (t?['note'] ?? '').toString());
    role = (t?['role'] ?? '').toString();
    scheduleMode = templateScheduleModeFromRecord(t ?? const {});
    scheduleSessions = [
      for (final session in templateSessionsFromRecord(t ?? const {}))
        _ScheduleSessionDraft(
          date: _dateOnly(session.date),
          isEvening: session.start.hour >= 12,
          start: session.start,
          end: session.end,
        ),
    ];
    if (scheduleSessions.isEmpty) {
      scheduleSessions = [
        _isNewBlankTemplate
            ? _emptySession(DateTime.now(), isEvening: false)
            : _morningSession(DateTime.now()),
      ];
    }
    _setInitialScheduleMode();
    leaderId = t?['leader_id'] as int?;
    final pl = (t?['place'] ?? '').toString();
    place = pl.isEmpty ? null : pl;
  }

  _ScheduleSessionDraft _morningSession(DateTime date) => _ScheduleSessionDraft(
        date: _dateOnly(date),
        isEvening: false,
        start: const TimeOfDay(hour: 9, minute: 0),
        end: const TimeOfDay(hour: 10, minute: 0),
      );

  _ScheduleSessionDraft _eveningSession(DateTime date) => _ScheduleSessionDraft(
        date: _dateOnly(date),
        isEvening: true,
        start: const TimeOfDay(hour: 16, minute: 0),
        end: const TimeOfDay(hour: 17, minute: 0),
      );

  _ScheduleSessionDraft _emptySession(
    DateTime date, {
    required bool isEvening,
  }) =>
      _ScheduleSessionDraft(
        date: _dateOnly(date),
        isEvening: isEvening,
      );

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  bool _isSameDate(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  List<DateTime> get _scheduleDates {
    final dates = <DateTime>[];
    for (final session in scheduleSessions) {
      final date = _dateOnly(session.date);
      if (!dates.any((existing) => _isSameDate(existing, date))) {
        dates.add(date);
      }
    }
    return dates..sort();
  }

  List<_ScheduleSessionDraft> _sessionsForDate(DateTime date) =>
      scheduleSessions
          .where((session) => _isSameDate(session.date, date))
          .toList()
        ..sort(
            (left, right) => _sortMinutes(left).compareTo(_sortMinutes(right)));

  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  int _sortMinutes(_ScheduleSessionDraft session) => session.start == null
      ? (session.isEvening ? 12 * 60 : 0)
      : _minutes(session.start!);

  void _sortScheduleSessions() {
    scheduleSessions.sort((left, right) {
      final dateComparison =
          _dateOnly(left.date).compareTo(_dateOnly(right.date));
      return dateComparison != 0
          ? dateComparison
          : _sortMinutes(left).compareTo(_sortMinutes(right));
    });
  }

  void _setInitialScheduleMode() {
    scheduleSessions = [...scheduleSessions]..sort((left, right) {
        final dateComparison =
            _dateOnly(left.date).compareTo(_dateOnly(right.date));
        return dateComparison != 0
            ? dateComparison
            : _sortMinutes(left).compareTo(_sortMinutes(right));
      });
    final date = _dateOnly(scheduleSessions.first.date);
    if (scheduleMode == TemplateScheduleMode.single) {
      scheduleSessions = [scheduleSessions.first.copyWith(date: date)];
    } else if (scheduleMode == TemplateScheduleMode.oneDay) {
      final daySessions = _sessionsForDate(date);
      final morning =
          daySessions.where((session) => !session.isEvening).firstOrNull;
      final evening =
          daySessions.where((session) => session.isEvening).firstOrNull;
      scheduleSessions = [
        morning ??
            (_isNewBlankTemplate
                ? _emptySession(date, isEvening: false)
                : _morningSession(date)),
        evening ??
            (_isNewBlankTemplate
                ? _emptySession(date, isEvening: true)
                : _eveningSession(date)),
      ]..sort(
          (left, right) => _sortMinutes(left).compareTo(_sortMinutes(right)));
    }
  }

  void _changeScheduleMode(TemplateScheduleMode mode) {
    if (scheduleMode == mode) return;
    final firstDate = _scheduleDates.first;
    final firstDay = _sessionsForDate(firstDate);
    setState(() {
      if (mode == TemplateScheduleMode.single) {
        scheduleSessions = [firstDay.first];
      } else if (mode == TemplateScheduleMode.oneDay) {
        final morning =
            firstDay.where((session) => !session.isEvening).firstOrNull;
        final evening =
            firstDay.where((session) => session.isEvening).firstOrNull;
        scheduleSessions = [
          morning ??
              (_isNewBlankTemplate
                  ? _emptySession(firstDate, isEvening: false)
                  : _morningSession(firstDate)),
          evening ??
              (_isNewBlankTemplate
                  ? _emptySession(firstDate, isEvening: true)
                  : _eveningSession(firstDate)),
        ];
      } else if (scheduleSessions.isEmpty) {
        scheduleSessions = [
          _isNewBlankTemplate
              ? _emptySession(DateTime.now(), isEvening: false)
              : _morningSession(DateTime.now()),
        ];
      }
      scheduleMode = mode;
      _sortScheduleSessions();
    });
  }

  Future<void> _pickScheduleDate(DateTime day) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (!mounted || selected == null) return;
    final selectedDate = _dateOnly(selected);
    if (_scheduleDates.any(
      (date) => !_isSameDate(date, day) && _isSameDate(date, selectedDate),
    )) {
      showSnack(context, 'កាលបរិច្ឆេទនេះមានក្នុងបញ្ជីរួចហើយ');
      return;
    }
    setState(() {
      scheduleSessions = [
        for (final session in scheduleSessions)
          session.copyWith(
            date: _isSameDate(session.date, day) ? selectedDate : session.date,
          ),
      ];
      _sortScheduleSessions();
    });
  }

  void _addScheduleTime(DateTime day) {
    final daySessions = _sessionsForDate(day);
    final hasMorning = daySessions.any((session) => !session.isEvening);
    final hasEvening = daySessions.any((session) => session.isEvening);
    final isEvening = hasMorning && (!hasEvening || !daySessions.length.isEven);
    setState(() {
      scheduleSessions.add(
        _emptySession(day, isEvening: isEvening),
      );
      _sortScheduleSessions();
    });
  }

  void _addScheduleDate() {
    final date = _scheduleDates.last.add(const Duration(days: 1));
    setState(() {
      scheduleSessions.add(_emptySession(date, isEvening: false));
      _sortScheduleSessions();
    });
  }

  void _removeScheduleDate(DateTime day) {
    if (_scheduleDates.length <= 1) return;
    setState(() {
      scheduleSessions.removeWhere((session) => _isSameDate(session.date, day));
    });
  }

  void _removeScheduleTime(_ScheduleSessionDraft session) {
    if (_sessionsForDate(session.date).length <= 1) return;
    setState(() => scheduleSessions.remove(session));
  }

  void _updateScheduleSession(
    _ScheduleSessionDraft session, {
    TimeOfDay? start,
    TimeOfDay? end,
  }) {
    final index = scheduleSessions.indexOf(session);
    if (index < 0) return;
    setState(() {
      var isEvening = session.isEvening;
      var updatedStart = start ?? session.start;
      var updatedEnd = end ?? session.end;
      if (scheduleMode == TemplateScheduleMode.single) {
        if (start != null) {
          isEvening = start.hour >= 12;
          if (updatedEnd != null && (updatedEnd.hour >= 12) != isEvening) {
            updatedEnd = _timeWithPeriod(updatedEnd, isEvening);
          }
        } else if (end != null && updatedStart == null) {
          isEvening = end.hour >= 12;
        }
      }
      scheduleSessions[index] = session.copyWith(
        start: updatedStart,
        end: updatedEnd,
        isEvening: isEvening,
      );
      _sortScheduleSessions();
    });
  }

  TimeOfDay _timeWithPeriod(TimeOfDay time, bool isEvening) => TimeOfDay(
        hour: time.hour % 12 + (isEvening ? 12 : 0),
        minute: time.minute,
      );

  @override
  void dispose() {
    title.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _save({bool asTemporaryCopy = false}) async {
    final name = title.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'សូមបញ្ចូលឈ្មោះគំរូ');
      return;
    }
    final state = context.read<AppState>();
    final nav = Navigator.of(context);
    final selectedLeaderId = state.leaders.any((leader) =>
            leader['id'] == leaderId && canAttendAsLeader(leader['status']))
        ? leaderId
        : null;
    if (scheduleSessions.any(
      (session) => session.start == null || session.end == null,
    )) {
      showSnack(context, 'សូមជ្រើសរើសម៉ោងចាប់ផ្តើម និងម៉ោងបញ្ចប់គ្រប់វេន');
      return;
    }
    final sessions = [
      for (final session in scheduleSessions)
        TemplateSession(
          date: session.date,
          start: session.start!,
          end: session.end!,
        ),
    ]..sort((left, right) {
        final dateComparison =
            _dateOnly(left.date).compareTo(_dateOnly(right.date));
        return dateComparison != 0
            ? dateComparison
            : _minutes(left.start).compareTo(_minutes(right.start));
      });
    for (final session in sessions) {
      if (_minutes(session.end) <= _minutes(session.start)) {
        showSnack(context, 'ម៉ោងបញ្ចប់ត្រូវនៅក្រោយម៉ោងចាប់ផ្តើម');
        return;
      }
    }
    if (reminderPresetId != null) {
      final preset = (await NotificationService.instance.loadReminderPresets())
          .where((item) => item.id == reminderPresetId)
          .firstOrNull;
      if (!mounted) return;
      if (preset != null) {
        for (final session in sessions) {
          final eventAt = DateTime(
            session.date.year,
            session.date.month,
            session.date.day,
            session.start.hour,
            session.start.minute,
          );
          if (!preset.scheduledAt(eventAt).isBefore(eventAt)) {
            showSnack(context, 'ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី');
            return;
          }
        }
      }
    }
    final firstSession = sessions.first;
    final v = <String, Object?>{
      'title': name,
      'role': role,
      'schedule_mode': scheduleMode.name,
      'schedule_sessions': [
        for (final session in sessions) session.toMap(),
      ],
      'start_time': fmtTime(firstSession.start),
      'end_time': fmtTime(firstSession.end),
      'leader_id': selectedLeaderId,
      'place': place ?? '',
      'note': note.text.trim(),
      'is_temporary': asTemporaryCopy || isTemporary ? 1 : 0,
      'archived': asTemporaryCopy ? 0 : widget.template?['archived'] ?? 0,
      'task_date': DateFormat('yyyy-MM-dd').format(firstSession.date),
      'reminder_preset_id': reminderPresetId ??
          (asTemporaryCopy || isTemporary ? 'evening' : null),
    };
    if (widget.template == null || asTemporaryCopy) {
      await Db.insert('templates', v);
    } else {
      await Db.update('templates', widget.template!['id'] as int, v);
    }
    await state.load();
    await NotificationService.instance.rescheduleAll();
    nav.pop(true);
  }

  Future<void> _chooseReminderPreset() async {
    final selectedId = await showReminderPresetPicker(
      context,
      selectedId: reminderPresetId,
    );
    if (mounted && selectedId != null) {
      setState(() => reminderPresetId = selectedId);
    }
  }

  Widget _timeTile(
    String label,
    TimeOfDay? t,
    ValueChanged<TimeOfDay?> onPick, {
    required bool? lockedIsEvening,
  }) {
    return ListTile(
      contentPadding:
          const EdgeInsets.only(left: 12, right: 12, top: 0, bottom: 0),
      minVerticalPadding: 0,
      visualDensity: const VisualDensity(vertical: -2),
      tileColor: Colors.white,
      shape: RoundedRectangleBorder(
          side: BorderSide(color: Colors.grey.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(12)),
      title: Transform.translate(
        offset: const Offset(0, -4),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
      subtitle: Transform.translate(
        offset: const Offset(0, -2),
        child: Text(t == null ? '—' : khTime(t),
            style: const TextStyle(fontSize: 16, color: Color(0xFF19191D))),
      ),
      // trailing: t == null
      //     ? null
      //     : IconButton(
      //         icon: const Icon(Icons.close, size: 18),
      //         onPressed: () => onPick(null)),
      onTap: () async {
        var initialTime =
            t ?? TimeOfDay(hour: lockedIsEvening == true ? 16 : 9, minute: 0);
        if (lockedIsEvening != null &&
            (initialTime.hour >= 12) != lockedIsEvening) {
          initialTime = _timeWithPeriod(initialTime, lockedIsEvening);
        }
        final selected = await showTimePicker(
          context: context,
          initialTime: initialTime,
        );
        if (!mounted || selected == null) return;
        if (lockedIsEvening != null &&
            (selected.hour >= 12) != lockedIsEvening) {
          showSnack(
            context,
            lockedIsEvening ? 'សូមជ្រើសរើសពេលល្ងាច' : 'សូមជ្រើសរើសពេលព្រឹក',
          );
          return;
        }
        onPick(selected);
      },
    );
  }

  Widget _buildScheduleDay(DateTime day) {
    final daySessions = _sessionsForDate(day);
    final allowEditingSessions =
        scheduleMode == TemplateScheduleMode.multipleDays;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Colors.grey.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              ListTile(
                tileColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                minVerticalPadding: 0,
                visualDensity: const VisualDensity(vertical: -1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.5)),
                ),
                leading: const Icon(Icons.calendar_today),
                title: Text(khDate(day)),
                onTap: () => _pickScheduleDate(day),
                trailing: allowEditingSessions && _scheduleDates.length > 1
                    ? IconButton(
                        alignment: Alignment.centerRight,
                        padding: EdgeInsets.only(right: 4),
                        constraints: const BoxConstraints(
                          minWidth: kMinInteractiveDimension,
                          minHeight: kMinInteractiveDimension,
                        ),
                        tooltip: 'លុបថ្ងៃនេះ',
                        onPressed: () => _removeScheduleDate(day),
                        icon:
                            const Icon(Icons.delete_outline, color: Colors.red),
                      )
                    : null,
              ),
              for (final session in daySessions) ...[
                SizedBox(
                  height: kMinInteractiveDimension,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                            'វេន ${kh(daySessions.indexOf(session) + 1)} · '
                            '${session.isEvening ? 'ល្ងាច' : 'ព្រឹក'}',
                            style: const TextStyle(
                                fontSize: 16, color: Colors.black87)),
                      ),
                      if (allowEditingSessions && daySessions.length > 1)
                        IconButton(
                          tooltip: 'លុបវេននេះ',
                          onPressed: () => _removeScheduleTime(session),
                          icon: const Icon(Icons.remove_circle_outline,
                              color: Colors.red),
                        )
                      else
                        const SizedBox(
                          width: kMinInteractiveDimension,
                          height: kMinInteractiveDimension,
                        ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _timeTile(
                        'ម៉ោងចាប់ផ្តើម',
                        session.start,
                        (value) {
                          if (value != null) {
                            _updateScheduleSession(session, start: value);
                          }
                        },
                        lockedIsEvening:
                            scheduleMode == TemplateScheduleMode.single
                                ? null
                                : session.isEvening,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _timeTile(
                        'ម៉ោងបញ្ចប់',
                        session.end,
                        (value) {
                          if (value != null) {
                            _updateScheduleSession(session, end: value);
                          }
                        },
                        lockedIsEvening:
                            scheduleMode == TemplateScheduleMode.single
                                ? session.start == null
                                    ? null
                                    : session.start!.hour >= 12
                                : session.isEvening,
                      ),
                    ),
                  ],
                ),
              ],
              if (allowEditingSessions)
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _addScheduleTime(day),
                      icon: const Icon(Icons.add),
                      label: const Text('បន្ថែមពេលវេលា'),
                    ),
                    const Spacer(),
                    Text(
                      'ថ្ងៃទី${kh(_scheduleDates.indexOf(day) + 1)}',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final mediaQuery = MediaQuery.of(context);
    final eligibleLeaders =
        s.leaders.where((leader) => canAttendAsLeader(leader['status']));
    final festivalTitles = <String>{
      for (final record in [...s.history, ...s.templates])
        if ((record['title'] ?? '').toString().trim().isNotEmpty)
          (record['title'] ?? '').toString().trim(),
      if (title.text.trim().isNotEmpty) title.text.trim(),
    }.toList()
      ..sort();
    final options =
        <String>{...roleOptionsOf(s), if (role.isNotEmpty) role}.toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template == null ? 'គំរូថ្មី' : 'កែគំរូ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.alarm),
            tooltip: 'កំណត់ការរំលឹក',
            onPressed: _chooseReminderPreset,
          ),
          IconButton(
              icon: const Icon(Icons.check),
              tooltip: 'រក្សាទុក',
              onPressed: _save),
        ],
      ),
      body: NotificationListener<AppDropdownMenuNotification>(
        onNotification: (notification) {
          if (_hasOpenDropdown != notification.isOpen) {
            setState(() => _hasOpenDropdown = notification.isOpen);
          }
          return true;
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            mediaQuery.viewInsets.bottom > 0 || _hasOpenDropdown
                ? mediaQuery.size.height + 16
                : 16,
          ),
          children: [
            AppDropdownButtonFormField<String>(
              key: ValueKey(title.text),
              initialValue: festivalTitles.contains(title.text.trim())
                  ? title.text.trim()
                  : null,
              isExpanded: true,
              searchable: true,
              searchLabel: (value) => value ?? '',
              onCreateItem: (name) async => name,
              hint: const Text('ជ្រើសរើសឈ្មោះបុណ្យ...'),
              decoration: const InputDecoration(
                  labelText: 'ឈ្មោះបុណ្យ',
                  border: OutlineInputBorder(),
                  labelStyle: TextStyle(color: Colors.grey, fontSize: 16),
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 16)),
              items: [
                for (final festivalTitle in festivalTitles)
                  DropdownMenuItem<String>(
                    value: festivalTitle,
                    child: Text(festivalTitle),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => title.text = value);
                }
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('មួយពេល'),
                  selected: scheduleMode == TemplateScheduleMode.single,
                  onSelected: (_) =>
                      _changeScheduleMode(TemplateScheduleMode.single),
                ),
                ChoiceChip(
                  label: const Text('មួយថ្ងៃ'),
                  selected: scheduleMode == TemplateScheduleMode.oneDay,
                  onSelected: (_) =>
                      _changeScheduleMode(TemplateScheduleMode.oneDay),
                ),
                ChoiceChip(
                  label: const Text('ច្រើនថ្ងៃ'),
                  selected: scheduleMode == TemplateScheduleMode.multipleDays,
                  onSelected: (_) =>
                      _changeScheduleMode(TemplateScheduleMode.multipleDays),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._scheduleDates.map(_buildScheduleDay),
            if (scheduleMode == TemplateScheduleMode.multipleDays)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _addScheduleDate,
                  icon: const Icon(Icons.add),
                  label: const Text('បន្ថែមថ្ងៃ'),
                ),
              ),
            const SizedBox(height: 12),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('ប្រភេទគំរូ'),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('បណ្ដោះអាសន្ន'),
                  selected: isTemporary,
                  onSelected: (_) => setState(() => isTemporary = true),
                ),
                ChoiceChip(
                  label: const Text('អចិន្ត្រៃយ៍'),
                  selected: !isTemporary,
                  onSelected: (_) => setState(() => isTemporary = false),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              isTemporary
                  ? 'គំរូនេះនឹងទៅបណ្ណសារបន្ទាប់ពីចាត់ព្រះសង្ឃទៅបុណ្យ។'
                  : 'គំរូនេះនឹងរក្សាទុករហូតដល់អ្នកលុបវា។',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            AppDropdownButtonFormField<String?>(
              initialValue: role.isEmpty ? null : role,
              isExpanded: true,
              hint: const Text('ជ្រើសរើសតួនាទី...'),
              decoration: const InputDecoration(
                  labelText: 'តួនាទី (សម្រាប់ Filter ព្រះសង្ឃ)',
                  labelStyle: TextStyle(color: Colors.grey, fontSize: 16),
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 16),
                  border: OutlineInputBorder()),
              items: [
                const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('គ្មានតួនាទី',
                        style: TextStyle(color: Colors.grey))),
                for (final x in options)
                  DropdownMenuItem<String?>(value: x, child: Text(x)),
              ],
              onChanged: (v) => setState(() => role = v ?? ''),
            ),
            const SizedBox(height: 12),
            AppDropdownButtonFormField<int?>(
              key: ValueKey(leaderId),
              initialValue: eligibleLeaders.any((l) => l['id'] == leaderId)
                  ? leaderId
                  : null,
              hint: const Text('ជ្រើសរើសអាចារ្យ...'),
              decoration: const InputDecoration(
                labelText: 'អាចារ្យ',
                border: OutlineInputBorder(),
                labelStyle: TextStyle(color: Colors.grey, fontSize: 16),
                hintStyle: TextStyle(color: Colors.grey, fontSize: 16),
              ),
              searchable: true,
              searchLabel: (value) => value == null
                  ? ''
                  : eligibleLeaders
                      .firstWhere((leader) => leader['id'] == value)['name']
                      .toString(),
              onCreateItem: (name) async {
                final id = await Db.insert('leaders', {'name': name});
                await s.load();
                return id;
              },
              items: [
                const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('គ្មានអាចារ្យ',
                        style: TextStyle(color: Colors.grey, fontSize: 14))),
                for (final l in eligibleLeaders)
                  DropdownMenuItem<int?>(
                      value: l['id'] as int, child: Text(l['name'])),
              ],
              onChanged: (v) => setState(() => leaderId = v),
            ),
            const SizedBox(height: 12),
            AppDropdownButtonFormField<String?>(
              initialValue:
                  s.places.any((x) => x['name'] == place) ? place : null,
              hint: const Text('ជ្រើសរើសទីតាំង...'),
              decoration: const InputDecoration(
                labelText: 'ទីតាំង',
                border: OutlineInputBorder(),
                labelStyle: TextStyle(color: Colors.grey, fontSize: 16),
                hintStyle: TextStyle(color: Colors.grey, fontSize: 16),
              ),
              searchable: true,
              searchLabel: (value) => value ?? '',
              onCreateItem: (name) async {
                await Db.insert('places', {'name': name});
                await s.load();
                return name;
              },
              items: [
                const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('គ្មានទីតាំង',
                        style: TextStyle(color: Colors.grey))),
                for (final x in s.places)
                  DropdownMenuItem<String?>(
                      value: x['name'] as String, child: Text(x['name'])),
              ],
              onChanged: (v) => setState(() => place = v),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: note,
              minLines: 2,
              maxLines: null,
              decoration: const InputDecoration(
                labelText: 'បញ្ជាក់ (មិនចាំបាច់)',
                hintText: 'ឧ. យកបាត្រ និង ស្រាក់...',
                labelStyle: TextStyle(color: Colors.grey, fontSize: 16),
                hintStyle: TextStyle(color: Colors.grey, fontSize: 16),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
                icon: const Icon(Icons.save),
                label: const Text('រក្សាទុកគំរូ'),
                onPressed: _save),
            if (widget.template != null &&
                widget.template!['is_temporary'] != 1)
              OutlinedButton.icon(
                icon: const Icon(Icons.save_as),
                label: const Text('រក្សាទុកជាគំរូបណ្ដោះអាសន្ន'),
                onPressed: () => _save(asTemporaryCopy: true),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
