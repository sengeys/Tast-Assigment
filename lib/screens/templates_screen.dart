// អេក្រង់គំរូការងារ និងអេក្រង់បង្កើត/កែគំរូ
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/khmer.dart';
import '../core/template_schedule.dart';
import '../data/db.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../widgets/app_relative_time_button.dart';
import '../widgets/dialogs.dart';
import '../widgets/reminder_preset_picker.dart';
import 'details_screen.dart';
import 'template_edit_screen.dart';

enum TemplateFilter { temporary, permanent, archived }

enum _TemplateCreationChoice { blank }

enum _TemplateAction { use, edit, reminder, delete, select }

// ---------------- 1. Templates (គំរូការងារ) ----------------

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
  final ValueNotifier<DateTime> _clock = ValueNotifier(DateTime.now());
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _clock.value = DateTime.now();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _clock.dispose();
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
      MaterialPageRoute(builder: (_) => TemplateEditScreen(template: template)),
    );
  }

  Future<void> _showTemplateActions(
    AppState state,
    Map<String, dynamic> template,
  ) async {
    final archived = template['archived'] == 1;
    const canDelete = true;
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
        await _deleteTemplates(
            state,
            {
              template['id'] as int,
            },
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
    if (preset != null) {
      final sessions = templateSessionsFromRecord(template);
      final times = sessions.isNotEmpty
          ? [
              for (final session in sessions)
                DateTime(session.date.year, session.date.month,
                    session.date.day, session.start.hour, session.start.minute),
            ]
          : date != null && startHour != null && startMinute != null
              ? [
                  DateTime(
                      date.year, date.month, date.day, startHour, startMinute)
                ]
              : <DateTime>[];
      for (final eventAt in times) {
        if (!preset.scheduledAt(eventAt).isBefore(eventAt)) {
          showSnack(context, 'ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី');
          return;
        }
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

  String _templateSubtitle(AppState state, Map<String, dynamic> template) {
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
    final initialIsTemporary = filter != TemplateFilter.permanent;
    final permanentTemplates = _newestFirstTemplates(
      state.templates.where(
        (template) =>
            template['is_temporary'] != 1 && template['archived'] != 1,
      ),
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
                : Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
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
            onPressed: () =>
                Navigator.pop(dialogContext, _TemplateCreationChoice.blank),
            icon: const Icon(Icons.add),
            label: const Text('បង្កើតថ្មីសុទ្ធ'),
          ),
        ],
      ),
    );
    if (!mounted || selection == null) return;

    final Widget templateScreen;
    if (selection == _TemplateCreationChoice.blank) {
      templateScreen = TemplateEditScreen(
        initialIsTemporary: initialIsTemporary,
      );
    } else if (selection is Map<String, dynamic>) {
      templateScreen = TemplateEditScreen(
        copyFrom: selection,
        initialIsTemporary: initialIsTemporary,
      );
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
    const canDelete = true;
    final temporaryTemplateCount = s.templates
        .where(
          (template) =>
              template['is_temporary'] == 1 && template['archived'] != 1,
        )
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
              onPressed: () =>
                  _deleteTemplates(s, Set<int>.of(_selectedTemplateIds)),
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
                          TemplateFilter.permanent =>
                            'មិនទាន់មានគំរូអចិន្ត្រៃយ៍',
                          TemplateFilter.archived =>
                            'មិនទាន់មានគំរូដែលបានប្រើរួច',
                        },
                        textAlign: TextAlign.center),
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
                    final createdAt = DateTime.tryParse(
                      (template['created_at'] ?? '').toString(),
                    )?.toLocal();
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
                          title: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: (template['title'] ?? '')
                                            .toString(),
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
                              ),
                              if (createdAt != null) ...[
                                const SizedBox(width: 8),
                                AppRelativeTimeButton(
                                  createdAt: createdAt,
                                  clock: _clock,
                                ),
                                const SizedBox(width: 2),
                              ],
                            ],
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
  static const _labels = ['បណ្ដោះអាសន្ន', 'អចិន្ត្រៃយ៍', 'បានប្រើរួច'];
  static const _icons = [
    Icons.event_note_outlined,
    Icons.push_pin_outlined,
    Icons.archive_outlined,
  ];

  final List<GlobalKey> _chipKeys = List.generate(
    TemplateFilter.values.length,
    (_) => GlobalKey(),
  );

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
          borderRadius: BorderRadius.circular(12),
          side: BorderSide.none,
        ),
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
