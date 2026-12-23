import 'package:material_ui/material_ui.dart';

import '../core/assignment_timeline_status.dart';

class AssignmentStatusFilterBar extends StatefulWidget {
  const AssignmentStatusFilterBar({
    super.key,
    required this.selectedIndex,
    required this.counts,
    required this.totalCount,
    required this.onSelected,
  });

  static const filters = <AssignmentTimelineStatus?>[
    null,
    AssignmentTimelineStatus.preparing,
    AssignmentTimelineStatus.nearTime,
    AssignmentTimelineStatus.inProgress,
    AssignmentTimelineStatus.completed,
  ];

  static const labels = <String>[
    'ទាំងអស់',
    'កំពុងត្រៀម',
    'ជិតដល់ម៉ោង',
    'កំពុងធ្វើកិច្ច',
    'បានបញ្ចប់',
  ];

  static const _icons = <IconData>[
    Icons.view_list_outlined,
    Icons.event_note_outlined,
    Icons.notifications_active_outlined,
    Icons.play_circle_outline,
    Icons.check_circle_outline,
  ];

  final int selectedIndex;
  final Map<AssignmentTimelineStatus, int> counts;
  final int totalCount;
  final ValueChanged<int> onSelected;

  @override
  State<AssignmentStatusFilterBar> createState() =>
      _AssignmentStatusFilterBarState();
}

class _AssignmentStatusFilterBarState extends State<AssignmentStatusFilterBar> {
  final List<GlobalKey> _chipKeys = List.generate(
      AssignmentStatusFilterBar.filters.length, (_) => GlobalKey());

  @override
  void didUpdateWidget(covariant AssignmentStatusFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _ensureSelectedChipVisible(widget.selectedIndex);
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
          borderRadius: borderRadius,
          color: backgroundColor,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                      ),
                      child: Row(
                        children: [
                          for (var index = 0;
                              index < AssignmentStatusFilterBar.filters.length;
                              index++)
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
    final status = AssignmentStatusFilterBar.filters[index];
    final count =
        status == null ? widget.totalCount : widget.counts[status] ?? 0;
    final showCount =
        status != null && status != AssignmentTimelineStatus.completed;

    return Padding(
      key: _chipKeys[index],
      padding: const EdgeInsets.only(right: 4, left: 4),
      child: ChoiceChip(
        avatar: Icon(AssignmentStatusFilterBar._icons[index], size: 18),
        showCheckmark: false,
        side: const BorderSide(style: BorderStyle.none),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: BorderSide.none),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AssignmentStatusFilterBar.labels[index]),
            if (showCount && count > 0) ...[
              Transform.translate(
                offset: const Offset(10, -6),
                child: Badge(
                  label: Text(count > 99 ? '99+' : '$count'),
                ),
              ),
            ],
          ],
        ),
        selected: widget.selectedIndex == index,
        onSelected: (_) {
          widget.onSelected(index);
          _ensureSelectedChipVisible(index);
        },
      ),
    );
  }
}
