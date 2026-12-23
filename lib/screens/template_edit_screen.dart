// Template creation and editing screen.
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/khmer.dart';
import '../core/roles.dart';
import '../core/statuses.dart';
import '../core/template_schedule.dart';
import '../data/db.dart';
import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../widgets/dialogs.dart';
import '../widgets/app_dropdown_button_form_field.dart';
import '../widgets/app_date_picker_tile.dart';
import '../widgets/app_schedule_tiles.dart';
import '../widgets/app_time_picker_tile.dart';
import '../widgets/app_text_icon_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/reminder_preset_picker.dart';
import '../widgets/schedule_editor.dart';

List<String> roleOptionsOf(AppState s) => [
  ...roleOrder,
  ...s.roles.where((x) => !roleOrder.contains(x)),
];

// ---------------- Template edit / create ----------------
class TemplateEditScreen extends StatefulWidget {
  final Map<String, dynamic>? template;
  final Map<String, dynamic>? copyFrom;
  final bool initialIsTemporary;
  const TemplateEditScreen({
    super.key,
    this.template,
    this.copyFrom,
    this.initialIsTemporary = true,
  }) : assert(template == null || copyFrom == null);

  @override
  State<TemplateEditScreen> createState() => _TemplateEditScreenState();
}

class _TemplateEditScreenState extends State<TemplateEditScreen> {
  late final TextEditingController title;
  late final TextEditingController note;
  String role = '';
  TimeOfDay? start, end;
  List<TemplateSession> scheduledSessions = [];
  int? leaderId;
  String? place;
  bool isTemporary = true;
  DateTime? date;
  String? reminderPresetId;

  @override
  void initState() {
    super.initState();
    final t = widget.template ?? widget.copyFrom;
    isTemporary = widget.template == null
        ? widget.initialIsTemporary
        : widget.template!['is_temporary'] == 1;
    reminderPresetId =
        (t?['reminder_preset_id'] ?? (isTemporary ? 'evening' : null))
            ?.toString();
    date = DateTime.tryParse((widget.template?['task_date'] ?? '').toString());
    title = TextEditingController(text: (t?['title'] ?? '').toString());
    note = TextEditingController(text: (t?['note'] ?? '').toString());
    role = (t?['role'] ?? '').toString();
    start = parseTime(t?['start_time']);
    end = parseTime(t?['end_time']);
    final savedSessions = templateSessionsFromRecord(t ?? const {});
    if (savedSessions.length > 1) scheduledSessions = savedSessions;
    leaderId = t?['leader_id'] as int?;
    final pl = (t?['place'] ?? '').toString();
    place = pl.isEmpty ? null : pl;
  }

  @override
  void dispose() {
    title.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _save({bool asTemporaryCopy = false}) async {
    final name = title.text.trim();
    if (name.isEmpty) {
      showSnack(context, 'សូមជ្រើសរើស ឬបន្ថែមឈ្មោះបុណ្យ');
      return;
    }
    final state = context.read<AppState>();
    final nav = Navigator.of(context);
    final selectedLeaderId =
        state.leaders.any(
          (leader) =>
              leader['id'] == leaderId && canAttendAsLeader(leader['status']),
        )
        ? leaderId
        : null;
    final sessions = scheduledSessions.isNotEmpty
        ? scheduledSessions
        : date != null && start != null && end != null
        ? [TemplateSession(date: date!, start: start!, end: end!)]
        : <TemplateSession>[];
    if (sessions.isNotEmpty && reminderPresetId != null) {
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
    final v = <String, Object?>{
      'title': name,
      'role': role,
      'start_time': fmtTime(start),
      'end_time': fmtTime(end),
      'leader_id': selectedLeaderId,
      'place': place ?? '',
      'note': note.text.trim(),
      'is_temporary': asTemporaryCopy || isTemporary ? 1 : 0,
      'archived': asTemporaryCopy ? 0 : widget.template?['archived'] ?? 0,
      'task_date': date == null ? null : DateFormat('yyyy-MM-dd').format(date!),
      'reminder_preset_id':
          reminderPresetId ??
          (asTemporaryCopy || isTemporary ? 'evening' : null),
    };
    await Db.saveTemplate(
      v,
      sessions,
      id: asTemporaryCopy ? null : widget.template?['id'] as int?,
    );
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

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final eligibleLeaders = s.leaders.where(
      (leader) => canAttendAsLeader(leader['status']),
    );
    final options = <String>{
      ...roleOptionsOf(s),
      if (role.isNotEmpty) role,
    }.toList();
    final festivalTitles = <String>{
      for (final record in [...s.history, ...s.templates])
        if ((record['title'] ?? '').toString().trim().isNotEmpty)
          (record['title'] ?? '').toString().trim(),
      if (title.text.trim().isNotEmpty) title.text.trim(),
    }.toList()..sort();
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
            onPressed: _save,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppDropdownButtonFormField<String>(
            initialValue: festivalTitles.contains(title.text)
                ? title.text
                : null,
            searchable: true,
            searchLabel: (value) => value ?? '',
            onCreateItem: (name) async => name,
            hint: const Text('ជ្រើសរើសឈ្មោះបុណ្យ...'),
            decoration: const InputDecoration(labelText: 'ឈ្មោះបុណ្យ'),
            items: [
              for (final name in festivalTitles)
                DropdownMenuItem(value: name, child: Text(name)),
            ],
            onChanged: (value) => setState(() => title.text = value ?? ''),
          ),
          const SizedBox(height: 12),
          AppDropdownButtonFormField<String?>(
            initialValue: role.isEmpty ? null : role,
            isExpanded: true,
            hint: const Text('ជ្រើសរើសតួនាទី...'),
            searchable: true,
            searchLabel: (value) => value ?? '',
            decoration: const InputDecoration(
              labelText: 'តួនាទី (សម្រាប់ Filter ព្រះសង្ឃ)',
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  'គ្មានតួនាទី',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              for (final x in options)
                DropdownMenuItem<String?>(value: x, child: Text(x)),
            ],
            onChanged: (v) => setState(() => role = v ?? ''),
          ),
          const SizedBox(height: 12),
          if (scheduledSessions.isEmpty)
            AppDatePickerTile(
              date: date,
              onChanged: (selected) => setState(() => date = selected),
            ),
          const SizedBox(height: 12),

          if (scheduledSessions.isEmpty)
            Row(
              children: [
                Expanded(
                  child: AppTimePickerTile(
                    label: 'ម៉ោងចាប់ផ្តើម',
                    time: start,
                    onChanged: (time) => setState(() => start = time),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTimePickerTile(
                    label: 'ម៉ោងបញ្ចប់',
                    time: end,
                    onChanged: (time) => setState(() => end = time),
                  ),
                ),
              ],
            ),
          if (scheduledSessions.isNotEmpty)
            for (final session in scheduledSessions)
              AppScheduleSessionTile(session: session),
          const SizedBox(height: 12),
          AppTextIconButton(
            onPressed: () async {
              final sessions = await showScheduleEditor(
                context,
                sessions: scheduledSessions,
                date: date ?? DateTime.now(),
                start: start,
                end: end,
              );
              if (!mounted || sessions == null) return;
              setState(() {
                scheduledSessions = sessions.length > 1 ? sessions : [];
                date = sessions.first.date;
                start = sessions.first.start;
                end = sessions.first.end;
              });
            },
            icon: Icons.edit_calendar_outlined,
            label: 'បន្ថែមថ្ងៃ និងពេលវេលា',
          ),
          const SizedBox(height: 12),
          AppDropdownButtonFormField<int?>(
            initialValue: eligibleLeaders.any((l) => l['id'] == leaderId)
                ? leaderId
                : null,
            hint: const Text('ជ្រើសរើសអាចារ្យ...'),
            searchable: true,
            onCreateItem: (name) async {
              final id = await Db.insert('leaders', {'name': name});
              await s.load();
              return id;
            },
            searchLabel: (value) => value == null
                ? ''
                : eligibleLeaders
                      .firstWhere((leader) => leader['id'] == value)['name']
                      .toString(),
            decoration: const InputDecoration(labelText: 'អាចារ្យ'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text(
                  'គ្មានអាចារ្យ',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              for (final leader in eligibleLeaders)
                DropdownMenuItem<int?>(
                  value: leader['id'] as int,
                  child: Text(leader['name']),
                ),
            ],
            onChanged: (value) => setState(() => leaderId = value),
          ),
          const SizedBox(height: 12),
          AppDropdownButtonFormField<String?>(
            key: ValueKey(place),
            initialValue: s.places.any((x) => x['name'] == place)
                ? place
                : null,
            hint: const Text('ជ្រើសរើសទីតាំង...'),
            searchable: true,
            onCreateItem: (name) async {
              await Db.insert('places', {'name': name});
              await s.load();
              return name;
            },
            searchLabel: (value) => value ?? '',
            decoration: const InputDecoration(labelText: 'ទីតាំង'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  'គ្មានទីតាំង',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              for (final x in s.places)
                DropdownMenuItem<String?>(
                  value: x['name'] as String,
                  child: Text(x['name']),
                ),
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
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: const Icon(Icons.save),
            label: const Text('រក្សាទុកគំរូ'),
            onPressed: _save,
          ),
          if (widget.template != null && widget.template!['is_temporary'] != 1)
            OutlinedButton.icon(
              icon: const Icon(Icons.save_as),
              label: const Text('រក្សាទុកជាគំរូបណ្ដោះអាសន្ន'),
              onPressed: () => _save(asTemporaryCopy: true),
            ),
        ],
      ),
    );
  }
}
