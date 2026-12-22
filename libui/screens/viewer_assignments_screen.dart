import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../core/access_control.dart';
import '../core/assignment_timeline_status.dart';
import '../core/khmer.dart';
import '../data/db.dart';
import '../services/notification_service.dart';
import '../widgets/assignment_status_filter_bar.dart';
import 'about_screen.dart';
import 'app_settings_screen.dart';
import 'documentation_screen.dart';
import 'history_actions.dart';
import 'history_detail_screen.dart';
import 'my_account_screen.dart';
import 'notification_inbox_screen.dart';
import 'notification_settings_screen.dart';

class ViewerAssignmentsScreen extends StatefulWidget {
  const ViewerAssignmentsScreen({super.key});

  @override
  State<ViewerAssignmentsScreen> createState() =>
      _ViewerAssignmentsScreenState();
}

class _ViewerAssignmentsScreenState extends State<ViewerAssignmentsScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final PageController _filterController;
  late final Timer _statusRefreshTimer;
  late Stream<List<Map<String, dynamic>>> _assignments;
  late final Future<String?> _viewerStaffName;
  int _selectedFilterIndex = 0;

  @override
  void initState() {
    super.initState();
    _filterController = PageController();
    _assignments = Db.watchMyAssignments();
    _viewerStaffName = _loadViewerStaffName();
    _statusRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<String?> _loadViewerStaffName() async {
    try {
      return await Db.getViewerStaffName();
    } on FirebaseException catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Viewer profile name',
        ),
      );
      return null;
    }
  }

  @override
  void dispose() {
    _statusRefreshTimer.cancel();
    _filterController.dispose();
    super.dispose();
  }

  void _retryLoading() {
    setState(() {
      _assignments = Db.watchMyAssignments();
    });
  }

  void _selectFilter(int index) {
    if (index != _selectedFilterIndex) {
      setState(() => _selectedFilterIndex = index);
    }
    if (_filterController.hasClients && index != _filterController.page) {
      _filterController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _buildAssignmentList({
    required List<Map<String, dynamic>> allAssignments,
    required List<Map<String, dynamic>> visibleAssignments,
    required bool needsIndexRefresh,
    required int filterIndex,
  }) {
    return ListView.builder(
      key: PageStorageKey<int>(filterIndex),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: visibleAssignments.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (allAssignments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'មិនទាន់មានប្រតិបត្តិការដែលភ្ជាប់នឹងគណនីនេះទេ។ ការចាត់តាំងថ្មីនឹងបង្ហាញដោយស្វ័យប្រវត្តិបន្ទាប់ពី Admin ចុច «Copy សារ និងរក្សាទុកប្រវត្តិ»។ ប៊ូតុង «រៀបចំប្រវត្តិសម្រាប់ Viewer» ប្រើសម្រាប់ប្រវត្តិចាស់ប៉ុណ្ណោះ។',
                    ),
                  )
                else if (visibleAssignments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'មិនមានប្រតិបត្តិការក្នុងស្ថានភាព '
                      '«${AssignmentStatusFilterBar.labels[filterIndex]}» ទេ។',
                    ),
                  ),
                if (needsIndexRefresh)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'ប្រវត្តិចាស់ខ្លះមិនទាន់មានព័ត៌មានលម្អិតសម្រាប់ Viewer ទេ។ សូមឲ្យ Owner/Admin ចុច «រៀបចំប្រវត្តិសម្រាប់ Viewer» ម្តង ដើម្បីបញ្ចូលប្រវត្តិចាស់។ ការចាត់តាំងថ្មីនឹងរៀបចំដោយស្វ័យប្រវត្តិពេលរក្សាទុក។',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        final assignment = visibleAssignments[index - 1];
        final detailAssignment = Map<String, dynamic>.from(assignment);
        if ((detailAssignment['staff_names'] ?? '').toString().trim().isEmpty) {
          detailAssignment['staff_names'] =
              detailAssignment['staff_name'] ?? '';
        }
        final date = DateTime.tryParse(
          (assignment['task_date'] ?? '').toString(),
        );
        final subtitle = [
          if (date != null) '${khDate(date)}, ${historyTimeText(assignment)}',
          if ((assignment['place'] ?? '').toString().isNotEmpty)
            'ទីតាំង៖ ${assignment['place']}',
          if ((assignment['leader'] ?? '').toString().isNotEmpty)
            'អាចារ្យ៖ ${assignment['leader']}',
          if ((assignment['staff_names'] ?? '').toString().isNotEmpty)
            'ព្រះសង្ឃ៖ ${assignment['staff_names']}',
        ].where((line) => line.isNotEmpty).join('\n');

        final isEnded = historyEnded(assignment);

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: isEnded
                ? Colors.white
                : Color.lerp(
                    Colors.white,
                    Theme.of(context).colorScheme.primaryContainer,
                    0.45,
                  ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: const CircleAvatar(
                child: Icon(Icons.event_available_outlined),
              ),
              title: Text((assignment['title'] ?? '').toString()),
              subtitle: Text(subtitle),
              isThreeLine: true,
              onTap: assignment['history_id'] is int
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HistoryDetailScreen(
                            id: assignment['history_id'] as int,
                            assignment: detailAssignment,
                          ),
                        ),
                      )
                  : null,
            ),
          ),
        );
      },
    );
  }

  void _openScreen(Widget screen) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Widget _drawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Material(
        color: const Color(0xFFF5F6F9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: color ?? theme.colorScheme.primary),
          title: Text(title),
          onTap: onTap,
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.tertiary,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: StreamBuilder<User?>(
              stream: FirebaseAuth.instance.userChanges(),
              initialData: FirebaseAuth.instance.currentUser,
              builder: (context, snapshot) {
                final user = snapshot.data;
                final displayName = user?.displayName?.trim();
                return FutureBuilder<String?>(
                  future: _viewerStaffName,
                  builder: (context, staffSnapshot) {
                    final name = displayName?.isNotEmpty == true
                        ? displayName!
                        : staffSnapshot.data ?? 'គណនីមិនមានឈ្មោះ';
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Text(
                          'Profile',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        CircleAvatar(
                          backgroundColor:
                              Theme.of(context).colorScheme.surface,
                          child: Icon(
                            Icons.person_rounded,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$name (${Db.authorization.role.label})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (user?.email != null)
                          Text(
                            user!.email!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          _drawerItem(
            icon: Icons.account_circle_outlined,
            title: 'គណនីរបស់ខ្ញុំ',
            onTap: () => _openScreen(const MyAccountScreen()),
          ),
          _drawerItem(
            icon: Icons.notifications_outlined,
            title: 'ការជូនដំណឹង',
            onTap: () => _openScreen(const NotificationSettingsScreen()),
          ),
          _drawerItem(
            icon: Icons.settings_outlined,
            title: 'ការកំណត់',
            onTap: () => _openScreen(const AppSettingsScreen()),
          ),
          _drawerItem(
            icon: Icons.menu_book_outlined,
            title: 'របៀបប្រើប្រាស់',
            onTap: () => _openScreen(const DocumentationScreen()),
          ),
          _drawerItem(
            icon: Icons.info_outline,
            title: 'អំពីយើង',
            onTap: () => _openScreen(const AboutScreen()),
          ),
          _drawerItem(
            icon: Icons.logout,
            title: 'ចាកចេញពីគណនី',
            color: Theme.of(context).colorScheme.error,
            onTap: FirebaseAuth.instance.signOut,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      endDrawer: _buildDrawer(),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('ប្រតិបត្តិការទៅបុណ្យ'),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: NotificationService.instance.inboxCount,
            builder: (context, unreadCount, _) => IconButton(
              tooltip: 'Notification',
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const NotificationInboxScreen(),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'បើក Sidebar menu',
            icon: const Icon(Icons.menu),
            onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _assignments,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('មិនអាចផ្ទុកប្រតិបត្តិការបានទេ៖ ${snapshot.error}'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _retryLoading,
                      child: const Text('ព្យាយាមម្ដងទៀត'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final assignments = snapshot.data!;
          final needsIndexRefresh = assignments.any(
            (assignment) =>
                (assignment['staff_names'] ?? '').toString().trim().isEmpty ||
                (assignment['message'] ?? '').toString().trim().isEmpty,
          );
          final now = DateTime.now();
          final statuses = assignments
              .map((assignment) =>
                  assignmentTimelineStatus(assignment, now: now))
              .toList(growable: false);
          final counts = <AssignmentTimelineStatus, int>{
            for (final status in AssignmentTimelineStatus.values) status: 0,
          };
          for (final status in statuses) {
            counts[status] = counts[status]! + 1;
          }

          return Column(
            children: [
              AssignmentStatusFilterBar(
                selectedIndex: _selectedFilterIndex,
                counts: counts,
                totalCount: assignments.length,
                onSelected: _selectFilter,
              ),
              Expanded(
                child: PageView.builder(
                  controller: _filterController,
                  itemCount: AssignmentStatusFilterBar.filters.length,
                  onPageChanged: (index) {
                    if (_selectedFilterIndex != index) {
                      setState(() => _selectedFilterIndex = index);
                    }
                  },
                  itemBuilder: (context, filterIndex) {
                    final filter =
                        AssignmentStatusFilterBar.filters[filterIndex];
                    final visibleAssignments = filter == null
                        ? assignments
                        : [
                            for (var index = 0;
                                index < assignments.length;
                                index++)
                              if (statuses[index] == filter) assignments[index],
                          ];
                    return _buildAssignmentList(
                      allAssignments: assignments,
                      visibleAssignments: visibleAssignments,
                      needsIndexRefresh: needsIndexRefresh,
                      filterIndex: filterIndex,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
