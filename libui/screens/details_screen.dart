// អេក្រង់ពេលវេលា ទីតាំង និងបញ្ជាក់
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/khmer.dart';
import '../core/statuses.dart';
import '../core/template_schedule.dart';
import '../data/db.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../widgets/dialogs.dart';
import '../widgets/app_button.dart';
import '../widgets/app_dropdown_button_form_field.dart';
import '../widgets/app_text_field.dart';
import '../widgets/reminder_preset_picker.dart';
import 'staff_select_screen.dart';
import 'templates_screen.dart';

// ---------------- 3. Details form ----------------
class DetailsScreen extends StatelessWidget {
  const DetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final mediaQuery = MediaQuery.of(context);
    final eligibleLeaders =
        s.leaders.where((leader) => canAttendAsLeader(leader['status']));
    final isTemporaryTemplate = s.template?['is_temporary'] == 1;
    final festivalTitles = <String>{
      for (final record in [...s.history, ...s.templates])
        if ((record['title'] ?? '').toString().trim().isNotEmpty)
          (record['title'] ?? '').toString().trim(),
      if (s.title.trim().isNotEmpty) s.title.trim(),
    }.toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
        title: const Text('ពេលវេលា និង ទីតាំង'),
        actions: [
          IconButton(
            icon: const Icon(Icons.alarm),
            tooltip: 'កំណត់ការរំលឹកកម្មវិធី',
            onPressed: () async {
              final selectedId = await showReminderPresetPicker(
                context,
                selectedId: s.reminderPresetId,
                allowDefault: true,
              );
              if (!context.mounted || selectedId == null) return;
              final reminderId =
                  selectedId == useGlobalReminderSetting ? null : selectedId;
              if (reminderId != null && s.start != null) {
                final presets =
                    await NotificationService.instance.loadReminderPresets();
                if (!context.mounted) return;
                for (final preset in presets) {
                  if (preset.id != reminderId) continue;
                  final eventAt =
                      DateTime(s.date.year, s.date.month, s.date.day)
                          .add(Duration(
                    hours: s.start!.hour,
                    minutes: s.start!.minute,
                  ));
                  if (!preset.scheduledAt(eventAt).isBefore(eventAt)) {
                    if (context.mounted) {
                      showSnack(
                        context,
                        'ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី',
                      );
                    }
                    return;
                  }
                  break;
                }
              }

              s.update(() => s.reminderPresetId = reminderId);
            },
          ),
          if (s.template != null && s.template!['id'] is int)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'កែគំរូ',
              onPressed: () async {
                final template = s.template!;
                final templateId = template['id'] as int;
                final saved = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TemplateEditScreen(template: template),
                  ),
                );
                if (!context.mounted || saved != true) return;
                for (final updatedTemplate in s.templates) {
                  if (updatedTemplate['id'] == templateId) {
                    s.startFromTemplate(updatedTemplate);
                    break;
                  }
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          mediaQuery.viewInsets.bottom > 0 ? mediaQuery.size.height + 16 : 16,
        ),
        children: [
          AppDropdownButtonFormField<String>(
            key: ValueKey(s.title),
            initialValue: festivalTitles.contains(s.title) ? s.title : null,
            isExpanded: true,
            searchable: true,
            searchLabel: (value) => value ?? '',
            onCreateItem: (name) async => name,
            hint: const Text('ជ្រើសរើសឈ្មោះបុណ្យ...'),
            decoration: const InputDecoration(
              labelText: 'ឈ្មោះបុណ្យ',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final title in festivalTitles)
                DropdownMenuItem<String>(
                  value: title,
                  child: Text(title),
                ),
            ],
            onChanged: isTemporaryTemplate
                ? null
                : (value) {
                    if (value != null) s.update(() => s.title = value);
                  },
          ),
          const SizedBox(height: 12),
          if (s.scheduledSessions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'កាលវិភាគដែលនឹងចាត់តាំង',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (s.editingId != null)
                        TextButton.icon(
                          onPressed: () => _editSchedule(context, s),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('កែ'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final session in s.scheduledSessions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${khDate(session.date)} · ${khTime(session.start)}',
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppDropdownButtonFormField<int?>(
            initialValue: eligibleLeaders.any((l) => l['id'] == s.leaderId)
                ? s.leaderId
                : null,
            hint: const Text('ជ្រើសរើសអាចារ្យ...'),
            decoration: const InputDecoration(
                labelText: 'អាចារ្យ', border: OutlineInputBorder()),
            searchable: true,
            searchLabel: (value) => value == null
                ? 'គ្មានអាចារ្យ'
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
                      style: TextStyle(color: Colors.grey))),
              for (final x in eligibleLeaders)
                DropdownMenuItem<int?>(
                    value: x['id'] as int, child: Text(x['name'])),
            ],
            onChanged: (v) => s.update(() => s.leaderId = v),
          ),
          const SizedBox(height: 12),
          AppDropdownButtonFormField<String?>(
            initialValue:
                s.places.any((x) => x['name'] == s.place) ? s.place : null,
            hint: const Text('ជ្រើសរើសទីតាំង...'),
            decoration: const InputDecoration(
                labelText: 'ទីតាំង', border: OutlineInputBorder()),
            searchable: true,
            searchLabel: (value) => value ?? 'គ្មានទីតាំង',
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
            onChanged: (v) => s.update(() => s.place = v),
          ),
          const SizedBox(height: 12),
          AppTextFormField(
            initialValue: s.note,
            minLines: 2,
            maxLines: null,
            decoration: const InputDecoration(
              labelText: 'បញ្ជាក់ (មិនចាំបាច់)',
              hintText: 'ឧ. យកបាត្រ និង ស្រាក់...',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => s.note = v,
          ),
          const SizedBox(height: 16),
          AppButton.icon(
            icon: const Icon(Icons.arrow_forward),
            label: const Text('បន្ទាប់: ជ្រើសរើសព្រះសង្ឃ'),
            onPressed: () => _goSelectMonks(context, s),
          ),
        ],
      ),
    );
  }

  Future<void> _editSchedule(BuildContext context, AppState state) async {
    final sessions = await showModalBottomSheet<List<TemplateSession>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AssignmentScheduleEditor(
        initialSessions: state.scheduledSessions,
      ),
    );
    if (!context.mounted || sessions == null) return;
    state.setScheduledSessions(sessions);
  }

  Future<void> _goSelectMonks(BuildContext context, AppState s) async {
    final messenger = ScaffoldMessenger.of(context);
    if (s.start == null || s.end == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('សូមកំណត់ម៉ោងចាប់ផ្តើម និងម៉ោងបញ្ចប់')));
      return;
    }
    if (s.reminderPresetId != null) {
      final presets = await NotificationService.instance.loadReminderPresets();
      if (!context.mounted) return;
      final preset =
          presets.where((item) => item.id == s.reminderPresetId).firstOrNull;
      if (preset != null) {
        final eventAt = DateTime(s.date.year, s.date.month, s.date.day).add(
          Duration(hours: s.start!.hour, minutes: s.start!.minute),
        );
        if (!preset.scheduledAt(eventAt).isBefore(eventAt)) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី'),
            ),
          );
          return;
        }
      }
    }
    if (s.end!.hour * 60 + s.end!.minute <=
        s.start!.hour * 60 + s.start!.minute) {
      messenger.showSnackBar(
          const SnackBar(content: Text('ម៉ោងបញ្ចប់ត្រូវនៅក្រោយម៉ោងចាប់ផ្តើម')));
      return;
    }
    final leaderConflicts = await s.findLeaderConflicts();
    if (!context.mounted) return;
    if (leaderConflicts.isNotEmpty) {
      String range(Map<String, dynamic> c) {
        final a = c['start_min'] as int, b = c['end_min'] as int;
        return '${khTime(TimeOfDay(hour: a ~/ 60, minute: a % 60))} - '
            '${khTime(TimeOfDay(hour: b ~/ 60, minute: b % 60))}';
      }

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.warning_amber, color: Colors.orange),
          title: const Text('អាចារ្យជាន់ពេលគ្នា'),
          content: SingleChildScrollView(
            child: Text([
              'អាចារ្យដែលបានជ្រើសរើសមានបុណ្យផ្សេងនៅថ្ងៃនេះរួចហើយ៖',
              '',
              for (final c in leaderConflicts) '• ${c['title']} (${range(c)})',
            ].join('\n')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('បិទ'),
            ),
          ],
        ),
      );
      return;
    }
    await s.refreshBusyStaffIds();
    if (!context.mounted) return;
    final removedCount = s.selected.where(s.busyStaffIds.contains).length;
    s.update(() {
      s.selected.removeWhere(s.busyStaffIds.contains);
      s.directInvites.removeWhere(s.busyStaffIds.contains);
      s.preacherIds.removeWhere(s.busyStaffIds.contains);
      s.preceptGiverIds.removeWhere(s.busyStaffIds.contains);
    });
    if (removedCount > 0) {
      messenger.showSnackBar(SnackBar(
        content: Text(
          'ព្រះសង្ឃ ${kh(removedCount)} អង្គជាន់ម៉ោងគ្នា ហើយត្រូវបានដោះជ្រើសរើស',
        ),
      ));
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StaffSelectScreen()),
    );
  }
}

class _ScheduleSessionDraft {
  _ScheduleSessionDraft({
    required this.date,
    required this.isEvening,
    this.start,
    this.end,
  });

  DateTime date;
  final bool isEvening;
  TimeOfDay? start;
  TimeOfDay? end;
}

class _AssignmentScheduleEditor extends StatefulWidget {
  const _AssignmentScheduleEditor({required this.initialSessions});

  final List<TemplateSession> initialSessions;

  @override
  State<_AssignmentScheduleEditor> createState() =>
      _AssignmentScheduleEditorState();
}

class _AssignmentScheduleEditorState extends State<_AssignmentScheduleEditor> {
  late final List<_ScheduleSessionDraft> _sessions;

  @override
  void initState() {
    super.initState();
    _sessions = [
      for (final session in widget.initialSessions)
        _ScheduleSessionDraft(
          date: _dateOnly(session.date),
          isEvening: session.start.hour >= 12,
          start: session.start,
          end: session.end,
        ),
    ];
    _sortSessions();
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  bool _isSameDate(DateTime left, DateTime right) =>
      left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;

  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  List<DateTime> get _dates {
    final dates = <DateTime>[];
    for (final session in _sessions) {
      if (!dates.any((date) => _isSameDate(date, session.date))) {
        dates.add(_dateOnly(session.date));
      }
    }
    return dates..sort();
  }

  List<_ScheduleSessionDraft> _sessionsForDate(DateTime date) =>
      _sessions.where((session) => _isSameDate(session.date, date)).toList()
        ..sort((left, right) {
          final leftMinute = left.start == null
              ? (left.isEvening ? 720 : 0)
              : _minutes(left.start!);
          final rightMinute = right.start == null
              ? (right.isEvening ? 720 : 0)
              : _minutes(right.start!);
          return leftMinute.compareTo(rightMinute);
        });

  void _sortSessions() {
    _sessions.sort((left, right) {
      final dateComparison =
          _dateOnly(left.date).compareTo(_dateOnly(right.date));
      if (dateComparison != 0) return dateComparison;
      final leftMinute = left.start == null
          ? (left.isEvening ? 720 : 0)
          : _minutes(left.start!);
      final rightMinute = right.start == null
          ? (right.isEvening ? 720 : 0)
          : _minutes(right.start!);
      return leftMinute.compareTo(rightMinute);
    });
  }

  Future<void> _pickDate(DateTime day) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (!mounted || selected == null) return;
    final selectedDate = _dateOnly(selected);
    if (_dates.any(
      (date) => !_isSameDate(date, day) && _isSameDate(date, selectedDate),
    )) {
      showSnack(context, 'កាលបរិច្ឆេទនេះមានក្នុងបញ្ជីរួចហើយ');
      return;
    }
    setState(() {
      for (final session in _sessions) {
        if (_isSameDate(session.date, day)) session.date = selectedDate;
      }
      _sortSessions();
    });
  }

  void _addDate() {
    final date = _dates.last.add(const Duration(days: 1));
    setState(() {
      _sessions.add(_ScheduleSessionDraft(date: date, isEvening: false));
      _sortSessions();
    });
  }

  void _addTime(DateTime day) {
    final daySessions = _sessionsForDate(day);
    final hasMorning = daySessions.any((session) => !session.isEvening);
    final hasEvening = daySessions.any((session) => session.isEvening);
    if (hasMorning && hasEvening) {
      showSnack(context, 'ថ្ងៃនេះមានវេនព្រឹក និងល្ងាចរួចហើយ');
      return;
    }
    setState(() {
      _sessions.add(
        _ScheduleSessionDraft(date: day, isEvening: hasMorning),
      );
      _sortSessions();
    });
  }

  void _removeDate(DateTime day) {
    if (_dates.length <= 1) return;
    setState(() {
      _sessions.removeWhere((session) => _isSameDate(session.date, day));
    });
  }

  void _removeTime(_ScheduleSessionDraft session) {
    if (_sessionsForDate(session.date).length <= 1) return;
    setState(() => _sessions.remove(session));
  }

  Future<void> _pickTime(
    _ScheduleSessionDraft session, {
    required bool isStart,
  }) async {
    final current = isStart ? session.start : session.end;
    final selected = await showTimePicker(
      context: context,
      initialTime:
          current ?? TimeOfDay(hour: session.isEvening ? 16 : 9, minute: 0),
    );
    if (!mounted || selected == null) return;
    if ((selected.hour >= 12) != session.isEvening) {
      showSnack(
        context,
        session.isEvening ? 'សូមជ្រើសរើសពេលល្ងាច' : 'សូមជ្រើសរើសពេលព្រឹក',
      );
      return;
    }
    setState(() {
      if (isStart) {
        session.start = selected;
      } else {
        session.end = selected;
      }
      _sortSessions();
    });
  }

  void _save() {
    if (_sessions
        .any((session) => session.start == null || session.end == null)) {
      showSnack(context, 'សូមជ្រើសរើសម៉ោងចាប់ផ្តើម និងម៉ោងបញ្ចប់គ្រប់វេន');
      return;
    }
    if (_sessions.any(
      (session) => _minutes(session.end!) <= _minutes(session.start!),
    )) {
      showSnack(context, 'ម៉ោងបញ្ចប់ត្រូវនៅក្រោយម៉ោងចាប់ផ្តើម');
      return;
    }
    Navigator.pop(
      context,
      [
        for (final session in _sessions)
          TemplateSession(
            date: session.date,
            start: session.start!,
            end: session.end!,
          ),
      ],
    );
  }

  Widget _buildDay(DateTime day) {
    final daySessions = _sessionsForDate(day);
    final hasMorning = daySessions.any((session) => !session.isEvening);
    final hasEvening = daySessions.any((session) => session.isEvening);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          ListTile(
            tileColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            minVerticalPadding: 0,
            visualDensity: const VisualDensity(vertical: -1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: Colors.grey.withValues(alpha: 0.5)),
            ),
            leading: const Icon(Icons.calendar_today),
            title: Text(khDate(day)),
            onTap: () => _pickDate(day),
            trailing: _dates.length > 1
                ? IconButton(
                    tooltip: 'លុបថ្ងៃនេះ',
                    onPressed: () => _removeDate(day),
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  )
                : null,
          ),
          for (var index = 0; index < daySessions.length; index++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'វេន ${kh(index + 1)} · '
                    '${daySessions[index].isEvening ? 'ល្ងាច' : 'ព្រឹក'}',
                    style: TextStyle(fontSize: 16, color: Colors.black87),
                  ),
                ),
                if (daySessions.length > 1)
                  IconButton(
                    tooltip: 'លុបវេននេះ',
                    onPressed: () => _removeTime(daySessions[index]),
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
            Row(
              children: [
                Expanded(
                  child: _timeTile(
                    'ម៉ោងចាប់ផ្តើម',
                    daySessions[index].start,
                    () => _pickTime(daySessions[index], isStart: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _timeTile(
                    'ម៉ោងបញ្ចប់',
                    daySessions[index].end,
                    () => _pickTime(daySessions[index], isStart: false),
                  ),
                ),
              ],
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: hasMorning && hasEvening ? null : () => _addTime(day),
              icon: const Icon(Icons.add),
              label: const Text('បន្ថែមពេលវេលា'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeTile(String label, TimeOfDay? time, VoidCallback onTap) =>
      ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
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
          child: Text(time == null ? '—' : khTime(time)),
        ),
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.only(left: 8, right: 4),
              minVerticalPadding: 0,
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(
                  side: BorderSide(color: Colors.grey.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(10),
                      topRight: Radius.circular(10))),
              title: const Text('កែប្រែកាលវិភាគ'),
              trailing: IconButton(
                tooltip: 'បិទ',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final date in _dates) _buildDay(date),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _addDate,
                      icon: const Icon(Icons.add),
                      label: const Text('បន្ថែមថ្ងៃ'),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check),
                    label: const Text('រក្សាទុកកាលវិភាគ'),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
