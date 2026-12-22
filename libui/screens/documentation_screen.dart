import 'package:material_ui/material_ui.dart';

class DocumentationScreen extends StatelessWidget {
  const DocumentationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('របៀបប្រើប្រាស់')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: colors.primaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'មគ្គុទ្ទេសក៍នេះពន្យល់ពីជំហានសំខាន់ៗក្នុងការបង្កើត និងរក្សាទុកការចាត់ព្រះសង្ឃទៅបុណ្យ។',
              ),
            ),
          ),
          const _GuideSection(
            icon: Icons.login,
            title: 'ចូលប្រើកម្មវិធី',
            steps: [
              'បញ្ចូលអ៊ីមែល និងពាក្យសម្ងាត់ដែលបានចុះឈ្មោះ រួចចុច «ចូល»។',
              'បើភ្លេចពាក្យសម្ងាត់ ចុច «ភ្លេចពាក្យសម្ងាត់?» បញ្ចូលអ៊ីមែល ហើយពិនិត្យប្រអប់សំបុត្រ។',
            ],
          ),
          const _GuideSection(
            icon: Icons.person_outline,
            title: 'My Account',
            steps: [
              'ពី Sidebar ជ្រើស «My Account» ដើម្បីមើលអ៊ីមែល និងប្ដូរឈ្មោះបង្ហាញ។',
              'ដើម្បីប្ដូរពាក្យសម្ងាត់ សូមបញ្ចូលពាក្យសម្ងាត់បច្ចុប្បន្ន ពាក្យសម្ងាត់ថ្មីយ៉ាងតិច ៦ តួអក្សរ និងបញ្ជាក់ពាក្យសម្ងាត់ថ្មី រួចចុច «ប្ដូរពាក្យសម្ងាត់»។',
            ],
          ),
          const _GuideSection(
            icon: Icons.add_circle_outline,
            title: 'បង្កើតការចាត់ទៅបុណ្យថ្មី',
            steps: [
              'នៅទំព័រដើម ចុចប៊ូតុង «+» ដើម្បីបើកគំរូបុណ្យ។ ជ្រើសគំរូដែលមាន ឬចុចប៊ូតុងបង្កើតគំរូថ្មី។',
              'បញ្ចូលឈ្មោះបុណ្យ កាលបរិច្ឆេទ និងម៉ោងចាប់ផ្ដើម/បញ្ចប់។ អាចបន្ថែមអាចារ្យ ទីតាំង និងសេចក្ដីបញ្ជាក់បាន។',
              'ចុច «បន្ទាប់: ជ្រើសរើសព្រះសង្ឃ»។ ម៉ោងបញ្ចប់ត្រូវនៅក្រោយម៉ោងចាប់ផ្ដើម ហើយការរំលឹកត្រូវកំណត់មុនម៉ោងចាប់ផ្ដើម។',
              'ជ្រើសរើសព្រះសង្ឃ រួចចុចប៊ូតុងបន្ទាប់។ អាចស្វែងរកតាមឈ្មោះ ឬត្រងតាមតួនាទី និងវស្សា។',
              'នៅទំព័រភារៈកិច្ចបន្ថែម អាចជ្រើសអ្នកសម្ដែងធម្មទេសនា អ្នកប្រទានសីល និងព្រះសង្ឃនិមន្តផ្ទាល់។ បន្ទាប់មកចុច «មើលសារ»។',
              'ពិនិត្យសាររួចចុច «Copy សារ និងរក្សាទុកប្រវត្តិ»។ សារនឹងត្រូវចម្លង ហើយការចាត់តាំងនឹងត្រូវរក្សាទុកក្នុងប្រវត្តិ។',
            ],
          ),
          const _GuideSection(
            icon: Icons.groups_outlined,
            title: 'ការជ្រើសរើសព្រះសង្ឃ',
            steps: [
              'ប្រើរូបកែវពង្រីកដើម្បីស្វែងរកឈ្មោះ និងប៊ូតុងត្រងដើម្បីមើលតាមតួនាទី ឬវស្សា។',
              'ជម្រើស «វស្សា» បង្ហាញភិក្ខុមុនសាមណេរ និងតម្រៀបតាមវស្សាច្រើនទៅតិច។ តួនាទីគណៈសង្ឃទាំងប្រាំមួយត្រូវបានរាប់ជាភិក្ខុ។',
              'កម្មវិធីដកអ្នកដែលមិនអាចចូលរួម ឬមានកម្មវិធីជាន់ម៉ោងចេញពីជម្រើស។ បើមានម៉ោងជាន់គ្នា សូមកែម៉ោង ឬជ្រើសរើសអ្នកផ្សេង។',
            ],
          ),
          const _GuideSection(
            icon: Icons.history,
            title: 'ប្រវត្តិការចាត់តាំង',
            steps: [
              'ទំព័រដើមបង្ហាញបុណ្យដែលបានរក្សាទុក។ ចុចលើបុណ្យដើម្បីមើលព័ត៌មានលម្អិត និងចម្លងសារឡើងវិញ។',
              'ចុចឱ្យជាប់លើបុណ្យ ដើម្បីកែប្រែ លុប ចម្លងសារ កំណត់ការរំលឹក ឬចូលរបៀបជ្រើសរើសច្រើន។',
              'ការលុបប្រវត្តិនឹងលុបព័ត៌មានចូលរួមដែលពាក់ព័ន្ធ និងដកវាចេញពីស្ថិតិផងដែរ។',
            ],
          ),
          const _GuideSection(
            icon: Icons.bookmarks_outlined,
            title: 'គំរូបុណ្យ',
            steps: [
              'ប្រើស្លាក «បណ្ដោះអាសន្ន», «អចិន្ត្រៃយ៍» និង «បានប្រើរួច» ដើម្បីប្ដូរបញ្ជីគំរូ។',
              'ចុចលើគំរូដែលមិនទាន់បានប្រើ ដើម្បីយកទៅបង្កើតការចាត់តាំង។ ចុចឱ្យជាប់ដើម្បីកែប្រែ កំណត់រំលឹក លុប ឬជ្រើសរើសច្រើន។',
              'គំរូបណ្ដោះអាសន្នអាចប្រើសម្រាប់កម្មវិធីកំណត់ថ្ងៃជាក់លាក់; គំរូអចិន្ត្រៃយ៍អាចយកមកប្រើម្តងហើយម្តងទៀត។',
            ],
          ),
          const _GuideSection(
            icon: Icons.manage_accounts_outlined,
            title: 'គ្រប់គ្រងទិន្នន័យ',
            steps: [
              'ពី Sidebar ចុច «គ្រប់គ្រងទិន្នន័យ» ដើម្បីបើកបញ្ជីរង រួចជ្រើសព្រះសង្ឃ អាចារ្យ ឬទីតាំងដែលចង់បន្ថែម ឬកែប្រែ។',
              'ស្ថានភាពព្រះសង្ឃ និងអាចារ្យមានឥទ្ធិពលលើការជ្រើសរើស និងការត្រួតពិនិត្យពេលជាន់គ្នា។ សូមធ្វើបច្ចុប្បន្នភាពនៅពេលស្ថានភាពប្រែប្រួល។',
              'អាចប្រើការស្វែងរក និងតម្រងតួនាទី/ស្ថានភាព/វស្សា ដើម្បីរកទិន្នន័យបានរហ័ស។',
            ],
          ),
          const _GuideSection(
            icon: Icons.bar_chart,
            title: 'ស្ថិតិ',
            steps: [
              'ចុចរូបតារាងនៅទំព័រដើម ដើម្បីមើលចំនួនបុណ្យ និងការចូលរួមតាមថ្ងៃ ខែ ឆ្នាំ ឬទាំងអស់។',
              'ប្រើតម្រងតួនាទី និងប្រភេទការចូលរួម ដើម្បីបង្រួមលទ្ធផល។ ចុចលើឈ្មោះដើម្បីមើលប្រវត្តិចូលរួមលម្អិត។',
            ],
          ),
          const _GuideSection(
            icon: Icons.notifications_outlined,
            title: 'ការជូនដំណឹង',
            steps: [
              'នៅ Sidebar ចូល «ការជូនដំណឹង» ដើម្បីបើក/បិទការរំលឹក និងជ្រើសចំនួននាទីមុនម៉ោង។ ត្រូវអនុញ្ញាត Notification ក្នុង Settings របស់ទូរស័ព្ទ។',
              'អាចកែសម្រួលម៉ោងរំលឹកតាមគំរូបាន។ រូបកណ្ដឹងនៅទំព័រដើមបើកប្រអប់សារជូនដំណឹង។',
            ],
          ),
          const _GuideSection(
            icon: Icons.settings_outlined,
            title: 'ការកំណត់ និងប្រើ Offline',
            steps: [
              'នៅ Sidebar ចូល «ការកំណត់» ដើម្បីប្ដូរពណ៌ Theme។',
              'ក្រោយពេលទិន្នន័យបានធ្វើសមកាលកម្មលើកដំបូង អាចមើល និងប្រើទិន្នន័យដែលបានរក្សាទុកនៅលើឧបករណ៍ពេលគ្មានអ៊ីនធឺណិត។ ការកែប្រែដែលរង់ចាំនឹងធ្វើសមកាលកម្មពេលភ្ជាប់អ៊ីនធឺណិតវិញ។',
              'ចុច «ចាកចេញពីគណនី» នៅ Sidebar ដើម្បីចាកចេញ។',
            ],
          ),
        ],
      ),
    );
  }
}

class _GuideSection extends StatelessWidget {
  const _GuideSection({
    required this.icon,
    required this.title,
    required this.steps,
  });

  final IconData icon;
  final String title;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final step in steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: color)),
                    Expanded(child: Text(step)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
