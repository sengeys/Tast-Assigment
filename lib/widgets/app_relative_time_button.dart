import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/relative_time.dart';

class AppRelativeTimeButton extends StatelessWidget {
  const AppRelativeTimeButton({
    super.key,
    required this.createdAt,
    required this.clock,
  });

  final DateTime createdAt;
  final ValueListenable<DateTime> clock;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(8));
    final colors = Theme.of(context).colorScheme;
    return PopupMenuButton<void>(
      tooltip: '',
      position: PopupMenuPosition.under,
      borderRadius: radius,
      shape: const RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      menuPadding: EdgeInsets.zero,
      itemBuilder: (context) => [
        PopupMenuItem<void>(
          child: Text(DateFormat('dd/MM/yyyy, h:mm a', 'en_US').format(createdAt)),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.08),
          borderRadius: radius,
        ),
        child: ValueListenableBuilder<DateTime>(
          valueListenable: clock,
          builder: (context, now, _) => Text(
            formatRelativeTime(createdAt, now),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}
