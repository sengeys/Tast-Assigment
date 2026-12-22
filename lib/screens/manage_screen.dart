import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/app_text_field.dart';
import '../core/khmer.dart';
import '../core/roles.dart';
import '../core/staff_avatar_color.dart';
import '../core/statuses.dart';
import '../data/db.dart';
import '../state/app_state.dart';
import 'manage_record_screen.dart';

enum ManageCategory {
  monks('ព្រះសង្ឃ', Icons.person_outline, 'staff', true, monkStatuses),
  leaders(
      'អាចារ្យ', Icons.person_pin_outlined, 'leaders', false, leaderStatuses),
  places('ទីតាំង', Icons.place_outlined, 'places', false, []);

  const ManageCategory(
    this.title,
    this.icon,
    this.table,
    this.withRole,
    this.statusOptions,
  );

  final String title;
  final IconData icon;
  final String table;
  final bool withRole;
  final List<String> statusOptions;

  List<Map<String, dynamic>> rows(AppState state) => switch (this) {
        ManageCategory.monks => state.staff,
        ManageCategory.leaders => state.leaders,
        ManageCategory.places => state.places,
      };
}

enum _RecordAction { edit, delete, select }

const _topLoadingBar = Positioned(
  left: 12,
  right: 12,
  child: SizedBox(
    height: 4,
    child: LinearProgressIndicator(
      borderRadius: BorderRadius.all(Radius.circular(4)),
    ),
  ),
);

class ManageScreen extends StatelessWidget {
  const ManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('គ្រប់គ្រងទិន្នន័យ')),
      body: ListView(
        children: [
          for (final category in ManageCategory.values)
            ListTile(
              leading: Icon(category.icon, color: theme.colorScheme.primary),
              title: Text(
                  '${category.title} (${kh(category.rows(state).length)})'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ManageCategoryScreen(category: category),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ManageCategoryScreen extends StatefulWidget {
  const ManageCategoryScreen({super.key, required this.category});

  final ManageCategory category;

  @override
  State<ManageCategoryScreen> createState() => _ManageCategoryScreenState();
}

class _ManageCategoryScreenState extends State<ManageCategoryScreen> {
  static const _pageSize = 20;
  static const _statusFilterMenuWidth = 240.0;
  static const _statusFilterMenuRightGap = 12.0;
  static const _sanghaFilter = '__sangha_group__';
  static const _vassaFilter = '__vassa_order__';
  static const _statusFilterPrefix = '__status__:';

  final ScrollController _scrollController = ScrollController();
  final Set<int> _selectedIds = {};
  final Set<String> _selectedStatuses = {};
  int _visibleRowCount = _pageSize;
  int _filteredRowCount = 0;
  bool _isLoadingMoreRows = false;
  bool _selectionMode = false;
  bool _searchExpanded = false;
  String query = '';
  String? filterValue;
  Timer? _loadMoreTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreRows);
  }

  @override
  void dispose() {
    _loadMoreTimer?.cancel();
    _scrollController
      ..removeListener(_loadMoreRows)
      ..dispose();
    super.dispose();
  }

  void _loadMoreRows() {
    if (!_scrollController.hasClients ||
        _isLoadingMoreRows ||
        _visibleRowCount >= _filteredRowCount ||
        _scrollController.position.extentAfter > 0) {
      return;
    }

    setState(() => _isLoadingMoreRows = true);
    _loadMoreTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        final remainingCount = _filteredRowCount - _visibleRowCount;
        if (remainingCount > 0) {
          _visibleRowCount +=
              remainingCount < _pageSize ? remainingCount : _pageSize;
        }
        _isLoadingMoreRows = false;
      });
    });
  }

  void _resetPagination() {
    _loadMoreTimer?.cancel();
    _isLoadingMoreRows = false;
    _visibleRowCount = _pageSize;
  }

  Future<void> _openRecordForm({Map<String, dynamic>? record}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ManageRecordScreen(
          categoryTitle: widget.category.title,
          table: widget.category.table,
          withRole: widget.category.withRole,
          statusOptions: widget.category.statusOptions,
          record: record,
        ),
      ),
    );
    if (saved == true && mounted) {
      await context.read<AppState>().load();
    }
  }

  void _toggleSelection(Map<String, dynamic> record) {
    final id = record['id'] as int;
    setState(() {
      _selectionMode = true;
      if (!_selectedIds.add(id)) _selectedIds.remove(id);
    });
  }

  void _cancelSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  int _filterCount(
    List<Map<String, dynamic>> rows,
    String? value,
  ) {
    if (value == null || value == _vassaFilter) return rows.length;
    if (value == _sanghaFilter) {
      return rows.where((record) => isSanghaRole(record['role'])).length;
    }
    if (widget.category.withRole) {
      return rows
          .where((record) => matchesRoleFilter(record['role'], value))
          .length;
    }
    return rows.where((record) => record['status'] == value).length;
  }

  String _filterOptionName(String value) =>
      value == _sanghaFilter ? 'គណៈសង្ឃ' : value;

  Color _statusColor(String status, ColorScheme colors) {
    switch (status) {
      case 'នៅវត្ត':
      case 'អាចធ្វើបាន':
        return Colors.green.shade700;
      case 'មិននៅវត្ត':
      case 'ទៅស្រុក':
      case 'មិនអាចធ្វើបាន':
        return Colors.orange.shade800;
      case 'លាចាកសិក្ខាបទ':
      case 'បានចេញពីវត្តហើយ':
      case 'ឈប់ធ្វើអាចារ្យ':
        return colors.error;
      case 'ធ្វើអាចារ្យធម្មតា':
        return colors.tertiary;
      default:
        return colors.primary;
    }
  }

  Widget _filterMenuItem({
    required String label,
    required int count,
    required bool selected,
  }) {
    final theme = Theme.of(context);
    final color = selected ? theme.colorScheme.primary : null;
    return Row(
      children: [
        if (selected)
          Icon(Icons.check_circle_outline, size: 20, color: color)
        else
          const SizedBox(width: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        const SizedBox(width: 12),
        Text(
          '(${kh(count)})',
          style: TextStyle(color: color),
        ),
      ],
    );
  }

  Widget _statusFilterMenuContent({
    required String label,
    required int count,
    required bool selected,
  }) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(
          selected ? Icons.check_circle : Icons.circle_outlined,
          size: 20,
          color: color,
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
        Text('(${kh(count)})', style: TextStyle(color: color)),
      ],
    );
  }

  Widget _statusFilterMenuItem({
    required String value,
    required String label,
    required int count,
    required bool selected,
  }) {
    return MenuItemButton(
      key: ValueKey('status-filter-$value'),
      closeOnActivate: false,
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, 44)),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      ),
      onPressed: () => setState(() {
        if (value.isEmpty) {
          _selectedStatuses.clear();
        } else {
          final status = value.substring(_statusFilterPrefix.length);
          if (!_selectedStatuses.add(status)) {
            _selectedStatuses.remove(status);
          }
        }
        _resetPagination();
      }),
      child: Semantics(
        checked: selected,
        child: _statusFilterMenuContent(
          label: label,
          count: count,
          selected: selected,
        ),
      ),
    );
  }

  Future<void> _showRecordActions(
    AppState state,
    Map<String, dynamic> record,
  ) async {
    const canDelete = true;
    final action = await showModalBottomSheet<_RecordAction>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                (record['name'] ?? '').toString(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('កែប្រែ'),
              onTap: () => Navigator.pop(sheetContext, _RecordAction.edit),
            ),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('លុប'),
                onTap: () => Navigator.pop(sheetContext, _RecordAction.delete),
              ),
            if (canDelete)
              ListTile(
                leading: const Icon(Icons.checklist),
                title: const Text('ជ្រើសរើស'),
                onTap: () => Navigator.pop(sheetContext, _RecordAction.select),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == _RecordAction.edit) {
      await _openRecordForm(record: record);
    } else if (action == _RecordAction.delete) {
      await _deleteRecords(
        state,
        {record['id'] as int},
        recordName: (record['name'] ?? '').toString(),
      );
    } else {
      _toggleSelection(record);
    }
  }

  Future<void> _deleteRecords(
    AppState state,
    Set<int> ids, {
    String? recordName,
  }) async {
    if (ids.isEmpty) return;
    final title = recordName == null
        ? 'លុប ${kh(ids.length)} ឈ្មោះដែលបានជ្រើសរើស?'
        : 'លុប "$recordName" ?';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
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
    await Db.deleteMany(widget.category.table, ids);
    await state.load();
    if (!mounted) return;
    _cancelSelection();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    const canDelete = true;
    final rows = widget.category.rows(state);
    final roleOptions = [
      ...roleOrder,
      ...state.roles.where((role) => !roleOrder.contains(role)),
    ];
    final filterOptions = widget.category.withRole
        ? [
            _sanghaFilter,
            'ភិក្ខុ',
            ...roleOptions.where(
              (role) => !isSanghaRole(role) && role != 'ភិក្ខុ',
            ),
          ]
        : <String>[];
    final statusOptions = widget.category.statusOptions;
    final filterField = widget.category.withRole ? 'role' : 'status';
    final isSanghaFilter =
        widget.category.withRole && filterValue == _sanghaFilter;
    final isVassaSort = widget.category.withRole && filterValue == _vassaFilter;
    final filteredRows = rows.where((record) {
      final name = (record['name'] ?? '').toString().toLowerCase();
      final matchesQuery = name.contains(query.toLowerCase());
      final bool matchesFilter;
      if (filterValue == null || isVassaSort) {
        matchesFilter = true;
      } else if (isSanghaFilter) {
        matchesFilter = isSanghaRole(record[filterField]);
      } else if (widget.category.withRole) {
        matchesFilter = matchesRoleFilter(record[filterField], filterValue);
      } else {
        matchesFilter = true;
      }
      final recordStatus = (record['status'] ??
              (statusOptions.isEmpty ? '' : statusOptions.first))
          .toString();
      final matchesStatus =
          _selectedStatuses.isEmpty || _selectedStatuses.contains(recordStatus);
      return matchesQuery && matchesFilter && matchesStatus;
    }).toList();
    if (isVassaSort) filteredRows.sort(compareStaffByVassa);
    _filteredRowCount = filteredRows.length;
    final visibleRowCount = filteredRows.length < _visibleRowCount
        ? filteredRows.length
        : _visibleRowCount;

    return Scaffold(
      appBar: AppBar(
        elevation: _searchExpanded ? 0 : null,
        scrolledUnderElevation: _searchExpanded ? 0 : null,
        leading: _selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'បោះបង់ការជ្រើសរើស',
                onPressed: _cancelSelection,
              )
            : null,
        title: _selectionMode
            ? Text('បានជ្រើសរើស (${kh(_selectedIds.length)})')
            : _searchExpanded
                ? AppTextField(
                    autofocus: true,
                    showFocusGlow: false,
                    decoration: const InputDecoration(
                      filled: true,
                      fillColor: Colors.transparent,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'ស្វែងរកឈ្មោះ',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      isDense: true,
                    ),
                    onChanged: (value) => setState(() {
                      query = value;
                      _resetPagination();
                    }),
                  )
                : Text('គ្រប់គ្រង${widget.category.title}'),
        actions: [
          if (!_selectionMode)
            IconButton(
              icon: Icon(_searchExpanded ? Icons.close : Icons.search),
              tooltip: _searchExpanded ? 'បិទការស្វែងរក' : 'ស្វែងរក',
              onPressed: () => setState(() {
                _searchExpanded = !_searchExpanded;
                if (!_searchExpanded) query = '';
                _resetPagination();
              }),
            ),
          if (!_selectionMode && filterOptions.isNotEmpty)
            PopupMenuButton<String>(
              menuPadding: const EdgeInsets.symmetric(vertical: 2),
              position: PopupMenuPosition.under,
              offset: const Offset(-12, 8),
              tooltip: 'ត្រងតាមគណៈសង្ឃ តួនាទី ឬវស្សា',
              icon: const Icon(Icons.filter_list),
              onSelected: (value) => setState(() {
                filterValue = value.isEmpty ? null : value;
                _resetPagination();
              }),
              itemBuilder: (context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  value: _vassaFilter,
                  child: _filterMenuItem(
                    label: 'វស្សា',
                    count: _filterCount(rows, _vassaFilter),
                    selected: filterValue == _vassaFilter,
                  ),
                ),
                for (final option in filterOptions)
                  PopupMenuItem<String>(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    value: option,
                    child: _filterMenuItem(
                      label: _filterOptionName(option),
                      count: _filterCount(rows, option),
                      selected: filterValue == option,
                    ),
                  ),
                const PopupMenuDivider(height: 0),
                PopupMenuItem<String>(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  value: '',
                  child: _filterMenuItem(
                    label: 'ទាំងអស់',
                    count: _filterCount(rows, null),
                    selected: filterValue == null,
                  ),
                ),
              ],
            ),
          if (!_selectionMode && statusOptions.isNotEmpty)
            IconTheme(
              data: const IconThemeData(size: 20),
              child: MenuAnchor(
                consumeOutsideTap: true,
                animated: true,
                alignmentOffset: const Offset(
                  -_statusFilterMenuWidth - _statusFilterMenuRightGap,
                  0,
                ),
                style: const MenuStyle(
                  alignment: AlignmentDirectional.bottomEnd,
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(vertical: 2),
                  ),
                ),
                menuChildren: [
                  SizedBox(
                    width: _statusFilterMenuWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 40,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'ស្ថានភាព',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 12),
                        for (final status in statusOptions)
                          _statusFilterMenuItem(
                            value: '$_statusFilterPrefix$status',
                            label: status,
                            count: rows.where((record) {
                              final recordStatus =
                                  (record['status'] ?? statusOptions.first)
                                      .toString();
                              return recordStatus == status;
                            }).length,
                            selected: _selectedStatuses.contains(status),
                          ),
                        const Divider(height: 12),
                        _statusFilterMenuItem(
                          value: '',
                          label: 'ទាំងអស់',
                          count: rows.length,
                          selected: _selectedStatuses.isEmpty,
                        ),
                      ],
                    ),
                  ),
                ],
                builder: (context, controller, child) => IconButton(
                  tooltip: 'ត្រងតាមស្ថានភាព',
                  icon: const Icon(Icons.more_vert, size: 24),
                  onPressed: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                ),
              ),
            ),
          if (canDelete && _selectionMode && _selectedIds.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'លុបឈ្មោះដែលបានជ្រើសរើស',
              onPressed: () => _deleteRecords(
                state,
                Set<int>.of(_selectedIds),
              ),
            ),
        ],
      ),
      body: rows.isEmpty &&
              !state.hasLoadedInitialSnapshot(widget.category.table)
          ? const Stack(children: [_topLoadingBar])
          : rows.isEmpty
              ? Center(
                  child: Text('មិនទាន់មានទិន្នន័យ${widget.category.title}'),
                )
              : filteredRows.isEmpty
                  ? const Center(child: Text('រកមិនឃើញទិន្នន័យ'))
                  : Stack(
                      children: [
                        ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.only(top: 8, bottom: 88),
                          itemCount: visibleRowCount,
                          itemBuilder: (context, index) {
                            final record = filteredRows[index];
                            final id = record['id'] as int;
                            final selected = _selectedIds.contains(id);
                            final colors = Theme.of(context).colorScheme;
                            final status = widget.category.statusOptions.isEmpty
                                ? ''
                                : (record['status'] ??
                                        widget.category.statusOptions.first)
                                    .toString();
                            final subtitle = [
                              if (widget.category.withRole) ...[
                                record['role'],
                                if (record['age'] != null)
                                  'វស្សា ${kh(record['age'])}',
                                record['phone'],
                              ],
                            ]
                                .where((value) =>
                                    value != null &&
                                    value.toString().isNotEmpty)
                                .join(' • ');
                            final borderRadius = BorderRadius.circular(12);
                            return Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? Color.lerp(
                                        Colors.white,
                                        Theme.of(context)
                                            .colorScheme
                                            .primaryContainer,
                                        0.45,
                                      )
                                    : const Color(0xFFF5F6F9),
                                borderRadius: borderRadius,
                              ),
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: borderRadius,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: borderRadius,
                                  ),
                                  leading: _selectionMode
                                      ? Checkbox(
                                          value: selected,
                                          shape: const CircleBorder(),
                                          activeColor: colors.primary,
                                          side:
                                              BorderSide(color: colors.primary),
                                          onChanged: (_) =>
                                              _toggleSelection(record),
                                        )
                                      : CircleAvatar(
                                          backgroundColor: staffAvatarColor(id),
                                          child: Icon(
                                            widget.category ==
                                                    ManageCategory.places
                                                ? widget.category.icon
                                                : Icons.person_outline,
                                            color: Colors.white,
                                          ),
                                        ),
                                  title: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          (record['name'] ?? '').toString(),
                                          style: const TextStyle(
                                            color: Color(0xFF757575),
                                          ),
                                        ),
                                      ),
                                      if (status.isNotEmpty) ...[
                                        const SizedBox(width: 8),
                                        ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: 132),
                                          child: Text(
                                            status,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.end,
                                            style: TextStyle(
                                              color:
                                                  _statusColor(status, colors),
                                              fontWeight: FontWeight.w500,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle:
                                      subtitle.isEmpty ? null : Text(subtitle),
                                  onTap: _selectionMode
                                      ? () => _toggleSelection(record)
                                      : () => _openRecordForm(record: record),
                                  onLongPress: _selectionMode
                                      ? () => _toggleSelection(record)
                                      : () => _showRecordActions(state, record),
                                ),
                              ),
                            );
                          },
                        ),
                        if (_isLoadingMoreRows) _topLoadingBar,
                      ],
                    ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'បន្ថែម${widget.category.title}',
        shape: const CircleBorder(),
        onPressed: _openRecordForm,
        child: const Icon(Icons.person_add),
      ),
    );
  }
}
