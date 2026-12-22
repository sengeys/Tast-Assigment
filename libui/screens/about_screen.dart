import 'package:package_info_plus/package_info_plus.dart';
import 'package:material_ui/material_ui.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('អំពីយើង')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Image.asset(
                    'assets/icons/icon.png',
                    width: 96,
                    height: 96,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'កម្មវិធីចាត់ព្រះសង្ឃទៅបុណ្យ',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'កម្មវិធីនេះជួយសម្រួលការរៀបចំ និងចាត់តាំងព្រះសង្ឃទៅចូលរួមកម្មវិធីបុណ្យ។ អ្នកអាចគ្រប់គ្រងព័ត៌មាន បង្កើតសារ រក្សាទុកប្រវត្តិ និងមើលស្ថិតិការចូលរួមបាននៅកន្លែងតែមួយ។',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Card(
                  child: Column(
                    children: const [
                      ListTile(
                        leading: Icon(Icons.groups_outlined),
                        title: Text('គ្រប់គ្រង និងជ្រើសរើសព្រះសង្ឃ'),
                      ),
                      Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.history),
                        title: Text('រក្សាទុកប្រវត្តិ និងមើលស្ថិតិ'),
                      ),
                      Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.notifications_outlined),
                        title: Text('កំណត់ការរំលឹកសម្រាប់កម្មវិធី'),
                      ),
                      Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.share_outlined),
                        title: Text(
                            'ប្រើប្រាស់​ Firebase ដើម្បីផ្ទុកទិន្នន័យ និងចែករំលែកទិន្នន័យរវាងឧបករណ៍ផ្សេងៗ'),
                      ),
                      Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.lock_outline),
                        title: Text(
                            'ការពារទិន្នន័យដោយប្រើប្រាស់ Firebase Authentication'),
                      ),
                      Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.cloud_outlined),
                        title: Text(
                            'ទិន្នន័យត្រូវបានផ្ទុកក្នុង Cloud Firestore ដើម្បីអាចចូលប្រើបានពីឧបករណ៍ផ្សេងៗ'),
                      ),
                      Divider(height: 1),
                      ListTile(
                        leading: Icon(Icons.backup_outlined),
                        title: Text(
                            'ប្រើ OneSignal និង FCM ដើម្បីផ្ញើការជូនដំណឹងទៅឧបករណ៍ផ្សេងៗ'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FutureBuilder<PackageInfo>(
                  future: _packageInfo,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        'មិនអាចអានកំណែ App បានទេ៖ ${snapshot.error}',
                        style: TextStyle(color: colors.error),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }

                    final packageInfo = snapshot.data!;
                    final build = packageInfo.buildNumber;
                    final version = build.isEmpty
                        ? packageInfo.version
                        : '${packageInfo.version}+$build';
                    return Text(
                      'Version $version',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                    );
                  },
                ),
                const SizedBox(height: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
