import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../data/db.dart';
import '../widgets/dialogs.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  bool _rebuildingViewerAssignments = false;

  Future<void> _rebuildViewerAssignments() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('រៀបចំប្រតិបត្តិការសម្រាប់ Viewer?'),
        content: const Text(
          'វានឹងអានតែអ្នកចូលរួម និងប្រវត្តិដែលជាប់នឹង Viewer Account ដែលបានបើកសិទ្ធិ ហើយបង្កើតបញ្ជីសម្រាប់គណនីទាំងនោះប៉ុណ្ណោះ។ វានៅតែប្រើ Firestore quota តាមចំនួនប្រវត្តិដែលត្រូវគ្នា។',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('បោះបង់'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('បន្ត'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _rebuildingViewerAssignments = true);
    try {
      final count = await Db.rebuildViewerAssignmentIndex();
      if (mounted) {
        showSnack(
          context,
          'បានរៀបចំប្រតិបត្តិការសម្រាប់ Viewer ចំនួន $count រួចរាល់។',
        );
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        showSnack(
          context,
          'មិនអាចរៀបចំប្រតិបត្តិការបានទេ៖ ${error.message ?? error.code}',
        );
      }
    } on StateError catch (error) {
      if (mounted) {
        showSnack(context, 'មិនអាចរៀបចំប្រតិបត្តិការបានទេ៖ $error');
      }
    } finally {
      if (mounted) setState(() => _rebuildingViewerAssignments = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('គ្រប់គ្រងគណនីដោយ Firebase Console')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'គម្រោងនេះកំពុងប្រើ Firebase Spark ដូច្នេះការបង្កើត និងកែសិទ្ធិគណនីធ្វើដោយដៃក្នុង Firebase Console។',
          ),
          SizedBox(height: 20),
          _ProvisioningStep(
            number: '១',
            title: 'បង្កើតគណនី Authentication',
            description:
                'ចូល Firebase Console > Authentication > Users > Add user។ បញ្ចូលអ៊ីមែល និងពាក្យសម្ងាត់ដំបូង រួចចម្លង UID របស់អ្នកប្រើ។',
          ),
          _ProvisioningStep(
            number: '២',
            title: 'កំណត់ Role ក្នុង Firestore',
            description:
                'ចូល Firestore Database > authorized_users > Add document។ ដាក់ Document ID ឲ្យដូច UID ហើយបន្ថែម enabled ជា Boolean true និង role ជា String តូច: owner, admin, editor ឬ viewer។',
          ),
          _ProvisioningStep(
            number: '៣',
            title: 'ភ្ជាប់គណនី Viewer',
            description:
                'សម្រាប់ role viewer បន្ថែម staffId ជា Number ដែលត្រូវនឹង ID របស់ព្រះសង្ឃក្នុង collection staff។ Role ផ្សេងអាចទុក staffId ជា null ឬមិនដាក់ field នេះ។',
          ),
          _ProvisioningStep(
            number: '៤',
            title: 'បិទ ឬលុបគណនី',
            description:
                'ដើម្បីបិទសិទ្ធិភ្លាមៗ កំណត់ enabled ជា Boolean false ក្នុង authorized_users។ បន្ទាប់មកអាចបិទ ឬលុបគណនីនៅ Authentication Console។',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ប្រតិបត្តិការទៅបុណ្យរបស់ Viewer',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ប្រើប៊ូតុងនេះដើម្បីរៀបចំប្រវត្តិចាស់សម្រាប់ Viewer Account ដែលបានបើកសិទ្ធិ និងភ្ជាប់ staffId។ ការចាត់តាំងថ្មី និងការកែប្រែបន្ទាប់នឹងធ្វើបច្ចុប្បន្នភាពសម្រាប់គណនីដែលពាក់ព័ន្ធដោយស្វ័យប្រវត្តិ។',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _rebuildingViewerAssignments
                        ? null
                        : _rebuildViewerAssignments,
                    icon: _rebuildingViewerAssignments
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync),
                    label: const Text('រៀបចំប្រវត្តិសម្រាប់ Viewer'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'សុវត្ថិភាព៖ កំណត់ role owner តែសម្រាប់ម្ចាស់ App ប៉ុណ្ណោះ។ កុំចែករំលែកពាក្យសម្ងាត់ Owner/Admin។',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProvisioningStep extends StatelessWidget {
  const _ProvisioningStep({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(child: Text(number)),
        title: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(title),
        ),
        subtitle: Text(description),
      ),
    );
  }
}
