// អេក្រង់មើលសារ និង Copy
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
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
                  label: Text(_isSaving
                      ? 'កំពុងរក្សាទុក...'
                      : s.editingId == null
                          ? 'Copy សារ និងរក្សាទុកប្រវត្តិ'
                          : 'Copy សារ និងរក្សាទុកការកែប្រែ'),
                  onPressed: _isSaving
                      ? null
                      : () async {
                          if (s.preachDharma && s.selectedPreachers.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'សូមជ្រើសរើសព្រះសង្ឃសម្រាប់សម្ដែងធម្មទេសនា',
                                ),
                              ),
                            );
                            return;
                          }
                          if (s.preceptsType != null &&
                              s.selectedPreceptGivers.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'សូមជ្រើសរើសព្រះសង្ឃសម្រាប់ប្រទានសីល',
                                ),
                              ),
                            );
                            return;
                          }
                          setState(() => _isSaving = true);
                          late final bool ok;
                          try {
                            ok = await s.copyAndSave();
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content:
                                        Text('មិនអាចរក្សាទុកបានទេ៖ $error')),
                              );
                            }
                            return;
                          } finally {
                            if (mounted) setState(() => _isSaving = false);
                          }
                          if (!context.mounted) return;
                          if (!ok) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text(
                                'ព្រះសង្ឃ ឬអាចារ្យជាន់ពេលគ្នា — មិនបានរក្សាទុក',
                              ),
                            ));
                            return;
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'បាន Copy និងរក្សាទុកប្រវត្តិរួចរាល់ ✔')));
                          Navigator.popUntil(context, (r) => r.isFirst);
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
