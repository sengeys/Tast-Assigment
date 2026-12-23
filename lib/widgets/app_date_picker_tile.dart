import 'package:material_ui/material_ui.dart';

import '../core/khmer.dart';

class AppDatePickerTile extends StatelessWidget {
  const AppDatePickerTile({
    required this.date,
    required this.onChanged,
    this.formatDate = khDate,
    this.trailing,
    super.key,
  });

  final DateTime? date;
  final ValueChanged<DateTime> onChanged;
  final String Function(DateTime) formatDate;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      tileColor: Colors.white,
      visualDensity: const VisualDensity(vertical: -1),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.grey),
        borderRadius: BorderRadius.circular(10),
      ),
      titleTextStyle: const TextStyle(color: Colors.black87, fontSize: 16),
      leading: const Icon(Icons.calendar_today, size: 22),
      title: Text(date == null ? '—, —/—/—' : formatDate(date!)),
      trailing: trailing,
      onTap: () async {
        final selected = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100, 12, 31),
        );
        if (context.mounted && selected != null) onChanged(selected);
      },
    );
  }
}
