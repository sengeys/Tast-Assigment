import 'package:material_ui/material_ui.dart';

import '../core/khmer.dart';
import '../core/template_schedule.dart';

class AppScheduleSessionTile extends StatelessWidget {
  const AppScheduleSessionTile({required this.session, super.key});

  final TemplateSession session;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.calendar_today),
      title: Text(khDate(session.date)),
      subtitle: Text('${khTime(session.start)} - ${khTime(session.end)}'),
    );
  }
}
