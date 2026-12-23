import 'package:material_ui/material_ui.dart';

import '../core/khmer.dart';

class AppTimePickerTile extends StatelessWidget {
  const AppTimePickerTile({
    required this.label,
    required this.time,
    required this.onChanged,
    super.key,
  });

  final String label;
  final TimeOfDay? time;
  final ValueChanged<TimeOfDay> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      tileColor: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.grey),
        borderRadius: BorderRadius.circular(10),
      ),
      title: Text(label, style: const TextStyle(fontSize: 12)),
      subtitle: Text(
        time == null ? '—' : khTime(time!),
        style: const TextStyle(fontSize: 16, color: Color(0xFF19191D)),
      ),
      onTap: () async {
        final selected = await showTimePicker(
          context: context,
          initialTime: time ?? const TimeOfDay(hour: 7, minute: 0),
        );
        if (context.mounted && selected != null) onChanged(selected);
      },
    );
  }
}
