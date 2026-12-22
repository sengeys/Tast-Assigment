import 'package:material_ui/material_ui.dart';

import '../core/khmer.dart';
import '../core/template_schedule.dart';
import 'dialogs.dart';

Future<List<TemplateSession>?> showScheduleEditor(
  BuildContext context, {
  required List<TemplateSession> sessions,
  required DateTime date,
  TimeOfDay? start,
  TimeOfDay? end,
}) => showModalBottomSheet<List<TemplateSession>>(
  context: context,
  isScrollControlled: true,
  builder: (_) =>
      _ScheduleEditor(sessions: sessions, date: date, start: start, end: end),
);

class _Draft {
  _Draft(this.date, this.start, this.end);
  DateTime date;
  TimeOfDay? start;
  TimeOfDay? end;
}

class _ScheduleEditor extends StatefulWidget {
  const _ScheduleEditor({
    required this.sessions,
    required this.date,
    this.start,
    this.end,
  });

  final List<TemplateSession> sessions;
  final DateTime date;
  final TimeOfDay? start;
  final TimeOfDay? end;

  @override
  State<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<_ScheduleEditor> {
  late final List<_Draft> drafts;

  @override
  void initState() {
    super.initState();
    drafts = widget.sessions.isEmpty
        ? [_Draft(_day(widget.date), widget.start, widget.end)]
        : [
            for (final session in widget.sessions)
              _Draft(_day(session.date), session.start, session.end),
          ];
  }

  DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);
  int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;
  List<DateTime> get days =>
      drafts.map((draft) => _day(draft.date)).toSet().toList()..sort();

  Future<void> _pickDate(DateTime day) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (!mounted || selected == null) return;
    final next = _day(selected);
    if (next != day && days.contains(next)) {
      showSnack(context, 'កាលបរិច្ឆេទនេះមានក្នុងបញ្ជីរួចហើយ');
      return;
    }
    setState(() {
      for (final draft in drafts.where((item) => item.date == day)) {
        draft.date = next;
      }
    });
  }

  Future<void> _pickTime(_Draft draft, bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          (isStart ? draft.start : draft.end) ??
          const TimeOfDay(hour: 7, minute: 0),
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (isStart) {
        draft.start = picked;
      } else {
        draft.end = picked;
      }
    });
  }

  void _save() {
    if (drafts.any((draft) => draft.start == null || draft.end == null)) {
      showSnack(context, 'សូមជ្រើសរើសម៉ោងចាប់ផ្តើម និងម៉ោងបញ្ចប់គ្រប់វេន');
      return;
    }
    final sessions =
        [
          for (final draft in drafts)
            TemplateSession(
              date: draft.date,
              start: draft.start!,
              end: draft.end!,
            ),
        ]..sort((a, b) {
          final date = a.date.compareTo(b.date);
          return date == 0
              ? _minutes(a.start).compareTo(_minutes(b.start))
              : date;
        });
    for (var i = 0; i < sessions.length; i++) {
      final session = sessions[i];
      if (_minutes(session.end) <= _minutes(session.start)) {
        showSnack(context, 'ម៉ោងបញ្ចប់ត្រូវនៅក្រោយម៉ោងចាប់ផ្តើម');
        return;
      }
      if (i > 0 &&
          sessions[i - 1].date == session.date &&
          _minutes(sessions[i - 1].end) > _minutes(session.start)) {
        showSnack(context, 'វេនទាំងនេះមានម៉ោងជាន់គ្នា');
        return;
      }
    }
    Navigator.pop(context, sessions);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .85,
    child: Column(
      children: [
        ListTile(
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
              for (final day in days)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.calendar_today),
                        title: Text(khDate(day)),
                        onTap: () => _pickDate(day),
                        trailing: days.length > 1
                            ? IconButton(
                                tooltip: 'លុបថ្ងៃនេះ',
                                onPressed: () => setState(
                                  () =>
                                      drafts.removeWhere((d) => d.date == day),
                                ),
                                icon: const Icon(Icons.delete_outline),
                              )
                            : null,
                      ),
                      for (final draft in drafts.where((d) => d.date == day))
                        Column(
                          children: [
                            Row(
                              children: [
                                const Expanded(child: Text('វេន')),
                                if (drafts.where((d) => d.date == day).length >
                                    1)
                                  IconButton(
                                    tooltip: 'លុបវេននេះ',
                                    onPressed: () =>
                                        setState(() => drafts.remove(draft)),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(child: _timeTile(draft, true)),
                                const SizedBox(width: 8),
                                Expanded(child: _timeTile(draft, false)),
                              ],
                            ),
                          ],
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(
                            () => drafts.add(_Draft(day, null, null)),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('បន្ថែមពេលវេលា'),
                        ),
                      ),
                    ],
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () {
                  final last = days.last;
                  if (last.year == 2100 && last.month == 12 && last.day == 31) {
                    showSnack(context, 'មិនអាចបន្ថែមថ្ងៃលើសឆ្នាំ ២១០០');
                    return;
                  }
                  setState(
                    () => drafts.add(
                      _Draft(
                        DateTime(last.year, last.month, last.day + 1),
                        null,
                        null,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('បន្ថែមថ្ងៃ'),
              ),
            ],
          ),
        ),
        SafeArea(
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

  Widget _timeTile(_Draft draft, bool isStart) {
    final time = isStart ? draft.start : draft.end;
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(10),
      ),
      title: Text(
        isStart ? 'ម៉ោងចាប់ផ្តើម' : 'ម៉ោងបញ្ចប់',
        style: const TextStyle(fontSize: 12),
      ),
      subtitle: Text(time == null ? '—' : khTime(time)),
      onTap: () => _pickTime(draft, isStart),
    );
  }
}
