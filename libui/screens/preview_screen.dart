// អេក្រង់មើលសារ និង Copy
import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../core/access_control.dart';
import '../state/app_state.dart';

// ---------------- 4. Preview & Copy ----------------
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key});

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final msg = s.buildMessage();
    final isEditor = s.authorization.role == AppRole.editor;
    return Scaffold(
      appBar: AppBar(title: const Text('មើលសារ')),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8)),
                  child: SingleChildScrollView(
                      child: SelectableText(msg,
                          style: const TextStyle(fontSize: 16, height: 1.3))),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: _isSaving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.copy),
                  label: Text(
                    _isSaving
                        ? isEditor
                            ? 'កំពុង Copy...'
                            : 'កំពុងរក្សាទុក...'
                        : isEditor
                            ? 'Copy សារ (មិនរក្សាទុកប្រវត្តិ)'
                            : s.editingId == null
                                ? 'Copy សារ និងរក្សាទុកប្រវត្តិ'
                                : 'Copy សារ និងរក្សាទុកការកែប្រែ',
                  ),
                  onPressed:
                      _isSaving ? null : () => _save(context, s, isEditor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save(
    BuildContext context,
    AppState state,
    bool isEditor,
  ) async {
    if (_isSaving) return;

    if (state.preachDharma && state.selectedPreachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('សូមជ្រើសរើសព្រះសង្ឃសម្រាប់សម្ដែងធម្មទេសនា'),
        ),
      );
      return;
    }
    if (state.preceptsType != null && state.selectedPreceptGivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('សូមជ្រើសរើសព្រះសង្ឃសម្រាប់ប្រទានសីល')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      if (isEditor) {
        final copied = await state.copyAndSave(saveHistory: false);
        if (!context.mounted) return;
        if (!copied) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'ព្រះសង្ឃ ឬអាចារ្យជាន់ពេលគ្នា — មិនអាច Copy បានទេ',
              ),
            ),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'បាន Copy សារ។ មិនបានរក្សាទុកប្រវត្តិទេ ព្រោះការដាក់សំណើត្រូវការមុខងារដែលកំពុងផ្អាក។',
            ),
          ),
        );
        Navigator.popUntil(context, (route) => route.isFirst);
        return;
      }

      late final bool saved;
      try {
        saved = await state.copyAndSave();
      } on FirebaseException catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'មិនអាចរក្សាទុកប្រតិបត្តិការបានទេ៖ ${error.message ?? error.code}',
            ),
          ),
        );
        return;
      }
      if (!context.mounted) return;
      if (!saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ព្រះសង្ឃ ឬអាចារ្យជាន់ពេលគ្នា — មិនបានរក្សាទុក'),
          ),
        );
        return;
      }

      final notificationError = state.lastAssignmentNotificationError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            notificationError == null
                ? 'បាន Copy និងរក្សាទុកប្រវត្តិរួចរាល់ ✔'
                : 'បាន Copy និងរក្សាទុកប្រវត្តិរួចរាល់ '
                    'ប៉ុន្តែមិនអាចផ្ញើ Notification បានទេ៖ '
                    '$notificationError',
          ),
        ),
      );
      Navigator.popUntil(context, (route) => route.isFirst);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
