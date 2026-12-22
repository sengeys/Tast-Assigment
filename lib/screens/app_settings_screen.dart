import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  static const _themeNames = [
    'បៃតងខៀវ',
    'ខៀវ',
    'ស្វាយ',
    'ទឹកក្រូច',
  ];
  bool _savingLanguage = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final selectedIndex = AppState.themeSeeds.indexOf(state.themeSeed);
    final isEnglish = state.language == AppLanguage.english;
    final themeNames =
        isEnglish ? const ['Teal', 'Blue', 'Purple', 'Orange'] : _themeNames;

    return Scaffold(
      appBar: AppBar(title: Text(isEnglish ? 'Settings' : 'ការកំណត់')),
      body: ListView(
        children: [
          ListTile(
            title: Text(isEnglish ? 'Theme appearance' : 'រូបរាង Theme'),
            subtitle: Text(isEnglish
                ? 'Choose the app color'
                : 'ជ្រើសរើសពណ៌សម្រាប់កម្មវិធី'),
          ),
          for (var index = 0; index < AppState.themeSeeds.length; index++)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: AppState.themeSeeds[index],
                radius: 14,
              ),
              title: Text(themeNames[index]),
              trailing: selectedIndex == index
                  ? const Icon(Icons.check_circle)
                  : null,
              selected: selectedIndex == index,
              onTap: () => state.setThemeSeed(index),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(isEnglish ? 'Language' : 'ភាសា'),
            subtitle: Text(
                isEnglish ? 'Choose the app language' : 'ជ្រើសរើសភាសាកម្មវិធី'),
          ),
          for (final language in AppLanguage.values)
            ListTile(
              title: Text(language.label),
              selected: state.language == language,
              trailing: state.language == language
                  ? const Icon(Icons.check_circle)
                  : null,
              onTap: _savingLanguage ? null : () => _setLanguage(language),
            ),
        ],
      ),
    );
  }

  Future<void> _setLanguage(AppLanguage language) async {
    setState(() => _savingLanguage = true);
    try {
      await context.read<AppState>().setLanguage(language);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('មិនអាចរក្សាទុកភាសាបានទេ៖ $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingLanguage = false);
    }
  }
}
