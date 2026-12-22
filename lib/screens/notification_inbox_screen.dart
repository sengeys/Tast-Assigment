import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/notification_service.dart';

class NotificationInboxScreen extends StatefulWidget {
  const NotificationInboxScreen({super.key});

  @override
  State<NotificationInboxScreen> createState() =>
      _NotificationInboxScreenState();
}

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  List<Map<String, dynamic>> _notifications = [];
  final Set<String> _selectedNotificationIds = {};
  bool _selectionMode = false;
  bool _loading = true;
  late final VoidCallback _inboxCountListener;

  @override
  void initState() {
    super.initState();
    _inboxCountListener = () => unawaited(_load());
    NotificationService.instance.inboxCount.addListener(_inboxCountListener);
    unawaited(_load());
  }

  @override
  void dispose() {
    NotificationService.instance.inboxCount.removeListener(_inboxCountListener);
    super.dispose();
  }

  Future<void> _load() async {
    await NotificationService.instance.reconcileDueNotifications();
    final notifications = await NotificationService.instance.loadInbox();
    if (!mounted) return;
    setState(() {
      _notifications = notifications;
      _selectedNotificationIds.removeWhere(
        (id) => !notifications.any(
          (notification) => notification['id']?.toString() == id,
        ),
      );
      if (notifications.isEmpty) _cancelSelection();
      _loading = false;
    });
  }

  String _notificationId(Map<String, dynamic> notification) =>
      (notification['id'] ?? '').toString();

  void _toggleSelection(Map<String, dynamic> notification) {
    final id = _notificationId(notification);
    setState(() {
      _selectionMode = true;
      if (!_selectedNotificationIds.add(id)) {
        _selectedNotificationIds.remove(id);
      }
    });
  }

  void _cancelSelection() {
    _selectionMode = false;
    _selectedNotificationIds.clear();
  }

  void _selectAll() {
    setState(() {
      _selectionMode = true;
      _selectedNotificationIds
        ..clear()
        ..addAll(_notifications.map(_notificationId));
    });
  }

  void _deselectAll() {
    setState(() => _selectedNotificationIds.clear());
  }

  Future<void> _clear() async {
    await NotificationService.instance.clearInbox();
    if (!mounted) return;
    setState(() {
      _notifications = [];
      _cancelSelection();
    });
  }

  Future<void> _deleteSelected() async {
    final ids = Set<String>.of(_selectedNotificationIds);
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('លុប ${ids.length} Notification ដែលបានជ្រើសរើស?'),
        content: const Text('Notification ដែលបានជ្រើសរើសនឹងត្រូវបានលុប។'),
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

    await NotificationService.instance.deleteInboxEntries(ids);
    if (!mounted) return;
    setState(() {
      _notifications.removeWhere(
        (notification) => ids.contains(_notificationId(notification)),
      );
      _cancelSelection();
    });
  }

  Future<void> _markAllAsRead() async {
    await NotificationService.instance.markAllInboxEntriesRead();
    if (!mounted) return;
    setState(() {
      for (final notification in _notifications) {
        notification['isRead'] = true;
      }
    });
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('លុប Notification ទាំងអស់?'),
        content: const Text('ការជូនដំណឹងទាំងអស់នឹងត្រូវបានលុប។'),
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
    if (confirmed == true) await _clear();
  }

  Future<void> _openNotification(
    Map<String, dynamic> notification,
    int index,
  ) async {
    await NotificationService.instance
        .markInboxEntryRead((notification['id'] ?? '').toString());
    if (!mounted) return;
    setState(() => _notifications[index]['isRead'] = true);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text((notification['title'] ?? '').toString()),
        content: Text(
          (notification['body'] ?? 'មិនមានព័ត៌មានបន្ថែម').toString(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('បិទ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: _selectionMode
            ? IconButton(
                tooltip: 'បោះបង់ការជ្រើសរើស',
                icon: const Icon(Icons.close),
                onPressed: () => setState(_cancelSelection),
              )
            : null,
        title: Text(
          _selectionMode
              ? 'បានជ្រើសរើស (${_selectedNotificationIds.length})'
              : 'Notification',
        ),
        actions: [
          if (_selectionMode) ...[
            IconButton(
              tooltip: 'ជ្រើសរើសទាំងអស់',
              icon: const Icon(Icons.select_all),
              onPressed:
                  _selectedNotificationIds.length == _notifications.length
                      ? null
                      : _selectAll,
            ),
            IconButton(
              tooltip: 'ដកជម្រើសទាំងអស់',
              icon: const Icon(Icons.deselect),
              onPressed: _selectedNotificationIds.isEmpty ? null : _deselectAll,
            ),
            if (_selectedNotificationIds.isNotEmpty)
              IconButton(
                tooltip: 'លុប Notification ដែលបានជ្រើសរើស',
                icon: const Icon(Icons.delete_outline),
                onPressed: _deleteSelected,
              ),
          ] else ...[
            if (_notifications.any(
              (notification) => notification['isRead'] != true,
            ))
              IconButton(
                tooltip: 'សម្គាល់ Notification ទាំងអស់ថាបានអាន',
                icon: const Icon(Icons.done_all),
                onPressed: _markAllAsRead,
              ),
            if (_notifications.isNotEmpty)
              IconButton(
                tooltip: 'លុប Notification ទាំងអស់',
                icon: const Icon(Icons.delete_sweep_outlined),
                onPressed: _confirmClear,
              ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? const Center(child: Text('មិនទាន់មាន Notification ទេ'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notification = _notifications[index];
                    final id = _notificationId(notification);
                    final selected = _selectedNotificationIds.contains(id);
                    final receivedAt = DateTime.tryParse(
                      (notification['receivedAt'] ?? '').toString(),
                    );
                    final colors = Theme.of(context).colorScheme;
                    final borderRadius = BorderRadius.circular(12);
                    return Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.secondaryContainer
                            : notification['isRead'] == true
                                ? Colors.white
                                : Color.lerp(Colors.white,
                                    colors.primaryContainer, 0.45),
                        border: selected
                            ? Border.all(color: colors.primary, width: 1.5)
                            : null,
                        borderRadius: borderRadius,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: borderRadius,
                        child: InkWell(
                          borderRadius: borderRadius,
                          onTap: _selectionMode
                              ? () => _toggleSelection(notification)
                              : () => _openNotification(notification, index),
                          onLongPress: () => _toggleSelection(notification),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _selectionMode
                                        ? Checkbox(
                                            value: selected,
                                            shape: const CircleBorder(),
                                            onChanged: (_) =>
                                                _toggleSelection(notification),
                                          )
                                        : CircleAvatar(
                                            child: Icon(
                                              Icons
                                                  .notifications_active_outlined,
                                              color: colors.primary,
                                            ),
                                          ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (notification['title'] ?? '')
                                                .toString(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (receivedAt != null) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              DateFormat('yyyy-MM-dd HH:mm')
                                                  .format(receivedAt),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if ((notification['body'] ?? '')
                                    .toString()
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    notification['body'].toString(),
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
