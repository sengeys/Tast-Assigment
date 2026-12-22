import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task_assignment/data/db.dart';
import 'package:task_assignment/screens/app_settings_screen.dart';
import 'package:task_assignment/screens/stats_screen.dart';
import 'package:task_assignment/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('statistics and language settings persist locally',
      (tester) async {
    await tester.runAsync(() async {
      final directory =
          await Directory.systemTemp.createTemp('task_stats_test_');
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      await databaseFactory.setDatabasesPath(directory.path);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final database = await Db.instance;
      final now = DateTime.now();
      final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final id = await database.insert('task_history', {
        'title': 'Festival example',
        'task_date': date,
      });
      await database.insert('task_staff', {
        'history_id': id,
        'staff_id': 1,
        'staff_name': 'នៅ យូឡុង',
        'task_date': date,
        'direct': 1,
      });
      final state = AppState();
      try {
        await state.load();
        Future<void> pumpIo() async {
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        }

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: StatsScreen()),
          ),
        );
        await pumpIo();
        expect(find.textContaining('មិនអាចផ្ទុកស្ថិតិបានទេ'), findsNothing);
        expect(find.textContaining('នៅ យូឡុង'), findsOneWidget);

        await tester.tap(find.byTooltip('បង្ហាញ/លាក់តាមឈ្មោះបុណ្យ'));
        await pumpIo();
        expect(find.text('Festival example'), findsOneWidget);
        await tester.tap(find.text('Festival example'));
        await pumpIo();
        final settings = await database.query(
          'app_meta',
          where: 'key = ?',
          whereArgs: ['preference:statsHiddenFestivalTitles'],
        );
        expect(settings.single['value'], '["Festival example"]');

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: AppSettingsScreen()),
          ),
        );
        await tester.tap(find.text('English'));
        await pumpIo();
        expect(find.text('Theme appearance'), findsOneWidget);
        final language = await database.query(
          'app_meta',
          where: 'key = ?',
          whereArgs: ['preference:appLanguage'],
        );
        expect(language.single['value'], '"en"');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        state.dispose();
        await database.close();
        await directory.delete(recursive: true);
      }
    });
  });
}
