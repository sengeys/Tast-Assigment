import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/input_styles.dart';
import '../core/khmer_lunar.dart';
import '../core/roles.dart';
import '../core/vassa.dart';
import '../data/db.dart';
import '../state/app_state.dart';
import '../widgets/dialogs.dart';
import '../widgets/app_text_field.dart';

enum _VassaInputMode { count, ordinationDate }

class ManageRecordScreen extends StatefulWidget {
  const ManageRecordScreen({
    super.key,
    required this.categoryTitle,
    required this.table,
    required this.withRole,
    required this.statusOptions,
    this.record,
  });

  final String categoryTitle;
  final String table;
  final bool withRole;
  final List<String> statusOptions;
  final Map<String, dynamic>? record;

  @override
  State<ManageRecordScreen> createState() => _ManageRecordScreenState();
}

class _ManageRecordScreenState extends State<ManageRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _vassaCountController;
  late final TextEditingController _ordinationDateController;
  late String _role;
  late String _status;
  _VassaInputMode _vassaInputMode = _VassaInputMode.count;
  DateTime? _ordinationDate;
  bool _ordinationDateError = false;
  bool _saving = false;
  bool _isSaved = false;
  bool _hasSavedRecord = false;
  bool _formEditing = false;
  late String _initialName;
  late String _initialPhone;
  late String _initialRole;
  late String _initialStatus;
  DateTime? _initialOrdinationDate;
  late String _initialVassaCount;
  late _VassaInputMode _initialVassaInputMode;
  int? _recordId;

  bool get _isEditing => _recordId != null;

  bool get _hasUnsavedChanges =>
      _nameController.text.trim() != _initialName ||
      _phoneController.text.trim() != _initialPhone ||
      _role != _initialRole ||
      _status != _initialStatus ||
      _dateKey(_ordinationDate) != _dateKey(_initialOrdinationDate) ||
      _vassaCountController.text.trim() != _initialVassaCount ||
      _vassaInputMode != _initialVassaInputMode;

  String _dateKey(DateTime? value) =>
      value?.toIso8601String().split('T').first ?? '';

  @override
  void initState() {
    super.initState();
    final record = widget.record;
    _nameController = TextEditingController(
      text: (record?['name'] ?? '').toString(),
    );
    _phoneController = TextEditingController(
      text: formatPhoneNumber((record?['phone'] ?? '').toString()),
    );
    _vassaCountController = TextEditingController(
      text: (record?['age'] ?? '').toString(),
    );
    _recordId = record?['id'] as int?;
    _role = (record?['role'] ?? '').toString();
    _ordinationDate =
        DateTime.tryParse((record?['ordination_date'] ?? '').toString());
    _vassaInputMode = record?['vassa_mode'] == vassaOrdinationDateMode
        ? _VassaInputMode.ordinationDate
        : _VassaInputMode.count;
    _ordinationDateController = TextEditingController(
      text: _ordinationDate == null ? '' : khDateFull(_ordinationDate!),
    );
    final savedStatus = (record?['status'] ?? '').toString();
    _status = widget.statusOptions.contains(savedStatus)
        ? savedStatus
        : widget.statusOptions.isEmpty
            ? ''
            : widget.statusOptions.first;
    _captureInitialValues();
    _formEditing = !_isEditing;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _vassaCountController.dispose();
    _ordinationDateController.dispose();
    super.dispose();
  }

  void _captureInitialValues() {
    _initialName = _nameController.text.trim();
    _initialPhone = _phoneController.text.trim();
    _initialRole = _role;
    _initialStatus = _status;
    _initialOrdinationDate = _ordinationDate;
    _initialVassaCount = _vassaCountController.text.trim();
    _initialVassaInputMode = _vassaInputMode;
  }

  void _editAfterSaving() {
    setState(() {
      _isSaved = false;
      _formEditing = true;
    });
  }

  void _adjustVassaCount(int adjustment) {
    final currentCount = int.tryParse(_vassaCountController.text.trim()) ?? 0;
    final updatedCount = currentCount + adjustment;
    if (updatedCount < 0) return;
    final text = updatedCount.toString();
    _vassaCountController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
  }

  void _toggleEditing() {
    if (!_formEditing) {
      setState(() => _formEditing = true);
      return;
    }

    if (_hasUnsavedChanges) {
      _nameController.text = _initialName;
      _phoneController.text = _initialPhone;
      _role = _initialRole;
      _status = _initialStatus;
      _ordinationDate = _initialOrdinationDate;
      _ordinationDateController.text = _initialOrdinationDate == null
          ? ''
          : khDateFull(_initialOrdinationDate!);
      _vassaCountController.text = _initialVassaCount;
      _vassaInputMode = _initialVassaInputMode;
      _ordinationDateError = false;
      _formKey.currentState?.reset();
    }
    setState(() => _formEditing = false);
  }

  Future<void> _selectOrdinationDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(1800);
    final currentDate = _ordinationDate ?? now;
    final initialDate = currentDate.isAfter(now)
        ? now
        : currentDate.isBefore(firstDate)
            ? firstDate
            : currentDate;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: now,
    );
    if (!mounted || selectedDate == null) return;
    setState(() {
      _ordinationDate =
          DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      _ordinationDateController.text = khDateFull(_ordinationDate!);
      _ordinationDateError = false;
    });
  }

  Future<void> _save() async {
    if (!_formEditing || _saving || !_formKey.currentState!.validate()) return;
    if (widget.withRole &&
        _vassaInputMode == _VassaInputMode.ordinationDate &&
        _ordinationDate == null) {
      setState(() => _ordinationDateError = true);
      return;
    }

    final now = DateTime.now();
    final vassaCount =
        widget.withRole && _vassaInputMode == _VassaInputMode.count
            ? int.parse(_vassaCountController.text.trim())
            : null;
    final savedOrdinationDate =
        widget.withRole && _vassaInputMode == _VassaInputMode.count
            ? ordinationDateForVassaCount(
                vassaCount: vassaCount!,
                throughDate: now,
                existingDate: _ordinationDate,
              )
            : _ordinationDate;
    if (widget.withRole && savedOrdinationDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('មិនអាចកំណត់ឆ្នាំបួសបានទេ។')),
      );
      return;
    }

    setState(() => _saving = true);
    final status = _status;
    final ordinationDate = _dateKey(savedOrdinationDate);
    final values = <String, Object?>{
      'name': _nameController.text.trim(),
      if (widget.withRole) 'role': _role,
      if (widget.withRole) 'phone': _phoneController.text.trim(),
      if (widget.withRole) 'ordination_date': ordinationDate,
      if (widget.withRole)
        'vassa_mode': _vassaInputMode == _VassaInputMode.count
            ? vassaCountMode
            : vassaOrdinationDateMode,
      if (widget.statusOptions.isNotEmpty) 'status': status,
    };
    if (widget.withRole && _vassaInputMode == _VassaInputMode.count) {
      values['age'] = vassaCount!;
    } else if (widget.withRole && !isVassaExcludedStatus(status)) {
      final vassaCount = completedVassaCount(
        ordinationDate: ordinationDate,
        throughDate: now,
      );
      if (vassaCount != null) values['age'] = vassaCount;
    }

    try {
      if (_recordId == null) {
        _recordId = await Db.insert(widget.table, values);
      } else {
        await Db.update(widget.table, _recordId!, values);
      }
      if (!mounted) return;
      _ordinationDate = savedOrdinationDate;
      _ordinationDateController.text =
          savedOrdinationDate == null ? '' : khDateFull(savedOrdinationDate);
      _captureInitialValues();
      setState(() {
        _isSaved = true;
        _hasSavedRecord = true;
        _formEditing = false;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('បានរក្សាទុកទិន្នន័យដោយជោគជ័យ។')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('មិនអាចរក្សាទុកទិន្នន័យបានទេ៖ $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final roleOptions = <String>{
      ...roleOrder,
      ...state.roles,
      if (_role.isNotEmpty) _role,
    }.toList();
    final statusOptions = <String>{
      ...widget.statusOptions,
      if (_status.isNotEmpty) _status,
    }.toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'ត្រឡប់ក្រោយ',
          onPressed: () =>
              Navigator.pop(context, _hasSavedRecord ? true : null),
        ),
        title: Text(
          '${_isEditing ? 'កែប្រែ' : 'បន្ថែម'}${widget.categoryTitle}',
        ),
        actions: [
          if (_isSaved)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'កែប្រែព័ត៌មាន',
              onPressed: _editAfterSaving,
            )
          else if (_isEditing || _hasSavedRecord)
            IconButton(
              tooltip: !_formEditing
                  ? 'កែប្រែព័ត៌មាន'
                  : _hasUnsavedChanges
                      ? 'បោះបង់ការកែប្រែ'
                      : 'បញ្ចប់ការកែប្រែ',
              icon: Icon(
                !_formEditing
                    ? Icons.edit_outlined
                    : _hasUnsavedChanges
                        ? Icons.close
                        : Icons.check,
              ),
              onPressed: _saving ? null : _toggleEditing,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppTextFormField(
              controller: _nameController,
              autofocus: !_isEditing,
              enabled: _formEditing,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'ឈ្មោះ',
                border: OutlineInputBorder(),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'សូមបញ្ចូលឈ្មោះ'
                  : null,
            ),
            if (widget.withRole) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _vassaInputMode == _VassaInputMode.count,
                onChanged: _formEditing
                    ? (_) => setState(
                          () => _vassaInputMode = _VassaInputMode.count,
                        )
                    : null,
                title: const Text('ចំនួនវស្សា'),
                subtitle: const Text('សម្រាប់បញ្ចូលចំនួនវស្សាតែម្ដង'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _vassaInputMode == _VassaInputMode.ordinationDate,
                onChanged: _formEditing
                    ? (_) => setState(() {
                          _vassaInputMode = _VassaInputMode.ordinationDate;
                          _ordinationDateError = false;
                        })
                    : null,
                title: const Text('ថ្ងៃខែឆ្នាំបួស'),
                subtitle: const Text('ជ្រើសរើសថ្ងៃខែឆ្នាំបួស'),
              ),
              if (_vassaInputMode == _VassaInputMode.count)
                AppTextFormField(
                  controller: _vassaCountController,
                  enabled: _formEditing,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'ចំនួនវស្សា',
                    border: OutlineInputBorder(),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'បន្ថែមវស្សា',
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 40,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          onPressed: _formEditing && !_saving
                              ? () => _adjustVassaCount(1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_up),
                        ),
                        IconButton(
                          tooltip: 'បន្ថយវស្សា',
                          constraints: const BoxConstraints.tightFor(
                            width: 40,
                            height: 40,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          onPressed: _formEditing && !_saving
                              ? () => _adjustVassaCount(-1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_down),
                        ),
                      ],
                    ),
                    suffixIconConstraints: const BoxConstraints.tightFor(
                      width: 80,
                      height: 40,
                    ),
                  ),
                  validator: (value) {
                    final count = int.tryParse((value ?? '').trim());
                    return count == null || count < 0
                        ? 'សូមបញ្ចូលចំនួនវស្សាជាលេខ'
                        : null;
                  },
                )
              else
                AppTextFormField(
                  controller: _ordinationDateController,
                  enabled: _formEditing,
                  readOnly: true,
                  onTap: _formEditing ? _selectOrdinationDate : null,
                  decoration: InputDecoration(
                    labelText: 'ថ្ងៃខែឆ្នាំបួស',
                    hintText: 'ជ្រើសរើសថ្ងៃខែឆ្នាំបួស',
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    errorBorder: const OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.red),
                    ),
                    errorText: _ordinationDateError
                        ? 'សូមជ្រើសរើសថ្ងៃខែឆ្នាំបួស'
                        : null,
                    suffix: Transform.translate(
                      offset: const Offset(0, 2),
                      child: const Icon(
                        Icons.calendar_today_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              AppInputFocusGlow(
                child: DropdownButtonFormField<String>(
                  initialValue: roleOptions.contains(_role) ? _role : '',
                  isExpanded: true,
                  style: appInputTextStyle,
                  decoration: const InputDecoration(
                    labelText: 'តួនាទី',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: '',
                      child: Text(
                        'ជ្រើសរើសតួនាទី...',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    for (final role in roleOptions)
                      DropdownMenuItem<String>(
                        value: role,
                        child: Text(role),
                      ),
                  ],
                  onChanged: _formEditing
                      ? (value) => setState(() => _role = value ?? '')
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              AppTextFormField(
                controller: _phoneController,
                enabled: _formEditing,
                keyboardType: TextInputType.phone,
                inputFormatters: const [PhoneNumberInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'លេខទូរស័ព្ទ',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (statusOptions.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppInputFocusGlow(
                child: DropdownButtonFormField<String>(
                  initialValue: _status,
                  isExpanded: true,
                  style: appInputTextStyle,
                  decoration: const InputDecoration(
                    labelText: 'ស្ថានភាព',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final status in statusOptions)
                      DropdownMenuItem<String>(
                        value: status,
                        child: Text(status),
                      ),
                  ],
                  onChanged: _formEditing
                      ? (value) {
                          if (value != null) setState(() => _status = value);
                        }
                      : null,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed:
                  _formEditing && !_saving && _hasUnsavedChanges ? _save : null,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('រក្សាទុក'),
            ),
          ],
        ),
      ),
    );
  }
}
