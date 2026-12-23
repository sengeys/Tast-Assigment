// អេក្រង់ពេលវេលា ទីតាំង និងបញ្ជាក់
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/khmer.dart';
import '../core/statuses.dart';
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
import 'staff_select_screen.dart';
import 'template_edit_screen.dart';

// ---------------- 3. Details form ----------------
class DetailsScreen extends StatelessWidget {
  const DetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final eligibleLeaders = s.leaders.where(
      (leader) => canAttendAsLeader(leader['status']),
    );
    final festivalTitles = <String>{
      for (final record in [...s.history, ...s.templates])
        if ((record['title'] ?? '').toString().trim().isNotEmpty)
          (record['title'] ?? '').toString().trim(),
      if (s.title.trim().isNotEmpty) s.title.trim(),
    }.toList()..sort();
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
              final reminderId = selectedId == useGlobalReminderSetting
                  ? null
                  : selectedId;
              if (reminderId != null && s.start != null) {
                final presets = await NotificationService.instance
                    .loadReminderPresets();
                if (!context.mounted) return;
                for (final preset in presets) {
                  if (preset.id != reminderId) continue;
                  final times = s.draftSessions.isEmpty
                      ? [
                          DateTime(
                            s.date.year,
                            s.date.month,
                            s.date.day,
                            s.start!.hour,
                            s.start!.minute,
                          ),
                        ]
                      : [
                          for (final session in s.draftSessions)
                            DateTime(
                              session.date.year,
                              session.date.month,
                              session.date.day,
                              session.start.hour,
                              session.start.minute,
                            ),
                        ];
                  for (final eventAt in times) {
                    if (!preset.scheduledAt(eventAt).isBefore(eventAt)) {
                      showSnack(
                        context,
                        'ពេលរំលឹកត្រូវតែមុនម៉ោងចាប់ផ្ដើមកម្មវិធី',
                      );
                      return;
                    }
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
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: 'រក្សាទុកជាគំរូ',
            onPressed: () async {
              final name = await askText(
                context,
                'ឈ្មោះគំរូ',
                initial: s.title,
              );
              if (name == null || name.isEmpty) return;
              await s.saveAsTemplate(name);
              if (context.mounted) {
                showSnack(context, 'បានរក្សាទុកជាគំរូរួចរាល់ ✔');
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppDropdownButtonFormField<String>(
            key: ValueKey(s.title),
            initialValue: festivalTitles.contains(s.title) ? s.title : null,
            searchable: true,
            searchLabel: (value) => value ?? '',
            onCreateItem: (name) async => name,
            hint: const Text('ជ្រើសរើសឈ្មោះបុណ្យ...'),
            decoration: const InputDecoration(labelText: 'ឈ្មោះបុណ្យ'),
            items: [
              for (final title in festivalTitles)
                DropdownMenuItem(value: title, child: Text(title)),
            ],
            onChanged: (value) {
              if (value != null) s.update(() => s.title = value);
            },
          ),
          const SizedBox(height: 12),
          if (s.scheduledSessions.isEmpty) ...[
            AppDatePickerTile(
              date: s.date,
              onChanged: (date) => s.update(() => s.date = date),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AppTimePickerTile(
                    label: 'ម៉ោងចាប់ផ្តើម',
                    time: s.start,
                    onChanged: (time) => s.update(() => s.start = time),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTimePickerTile(
                    label: 'ម៉ោងបញ្ចប់',
                    time: s.end,
                    onChanged: (time) => s.update(() => s.end = time),
                  ),
                ),
              ],
            ),
          ] else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('កាលវិភាគដែលនឹងចាត់តាំង'),
                for (final session in s.scheduledSessions)
                  AppScheduleSessionTile(session: session),
              ],
            ),
          const SizedBox(height: 12),
          AppTextIconButton(
            onPressed: () async {
              final sessions = await showScheduleEditor(
                context,
                sessions: s.draftSessions,
                date: s.date,
                start: s.start,
                end: s.end,
              );
              if (context.mounted && sessions != null) {
                s.setScheduledSessions(sessions);
              }
            },
            icon: Icons.edit_calendar_outlined,
            label: 'បន្ថែមថ្ងៃ និងពេលវេលា',
          ),
          const SizedBox(height: 12),
          AppDropdownButtonFormField<int?>(
            initialValue: eligibleLeaders.any((l) => l['id'] == s.leaderId)
                ? s.leaderId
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
            onChanged: (value) => s.update(() => s.leaderId = value),
          ),
          const SizedBox(height: 12),
          AppDropdownButtonFormField<String?>(
            initialValue: s.places.any((x) => x['name'] == s.place)
                ? s.place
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
            ),
            onChanged: (v) => s.note = v,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.arrow_forward),
            label: const Text('បន្ទាប់: ជ្រើសរើសព្រះសង្ឃ'),
            onPressed: () => _goSelectMonks(context, s),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _goSelectMonks(BuildContext context, AppState s) async {
    final messenger = ScaffoldMessenger.of(context);
    if (s.title.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('សូមជ្រើសរើស ឬបន្ថែមឈ្មោះបុណ្យ')),
      );
      return;
    }
    if (s.start == null || s.end == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('សូមកំណត់ម៉ោងចាប់ផ្តើម និងម៉ោងបញ្ចប់')),
      );
      return;
    }
    if (s.reminderPresetId != null) {
      final presets = await NotificationService.instance.loadReminderPresets();
      if (!context.mounted) return;
      final preset = presets
          .where((item) => item.id == s.reminderPresetId)
          .firstOrNull;
      if (preset != null) {
        for (final session in s.draftSessions) {
          final eventAt = DateTime(
            session.date.year,
            session.date.month,
            session.date.day,
            session.start.hour,
            session.start.minute,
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
    }
    if (s.end!.hour * 60 + s.end!.minute <=
        s.start!.hour * 60 + s.start!.minute) {
      messenger.showSnackBar(
        const SnackBar(content: Text('ម៉ោងបញ្ចប់ត្រូវនៅក្រោយម៉ោងចាប់ផ្តើម')),
      );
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
            child: Text(
              [
                'អាចារ្យដែលបានជ្រើសរើសមានបុណ្យផ្សេងជាន់កាលវិភាគរួចហើយ៖',
                '',
                for (final c in leaderConflicts)
                  '• ${c['title']} (${khDate(DateTime.parse(c['task_date'] as String))} · ${range(c)})',
              ].join('\n'),
            ),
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
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'ព្រះសង្ឃ ${kh(removedCount)} អង្គជាន់ម៉ោងគ្នា ហើយត្រូវបានដោះជ្រើសរើស',
          ),
        ),
      );
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StaffSelectScreen()),
    );
  }
}
