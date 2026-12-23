import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task_assignment/core/template_schedule.dart';
import 'package:task_assignment/data/db.dart';
import 'package:task_assignment/data/local_preferences.dart';
import 'package:task_assignment/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('migrates existing settings and stores subsequent changes in SQLite',
      () async {
    final directory = await Directory.systemTemp.createTemp('task_prefs_test_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(directory.path);
    final oldDatabase = await openDatabase(
      '${directory.path}${Platform.pathSeparator}task_assign.db',
      version: 14,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE staff(id INTEGER PRIMARY KEY, ordination_date TEXT)',
        );
        await db.execute(
          'CREATE TABLE app_meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE templates(id INTEGER PRIMARY KEY, title TEXT)',
        );
        await db.execute('CREATE TABLE task_history('
            'id INTEGER PRIMARY KEY, task_date TEXT, start_min INTEGER, end_min INTEGER)');
        await db.insert('task_history', {
          'id': 1,
          'task_date': '2026-12-22',
          'start_min': 540,
          'end_min': 600,
        });
        await db.insert('staff', {'id': 1, 'ordination_date': '2020-01-01'});
        await db.insert('staff', {'id': 2, 'ordination_date': null});
      },
    );
    await oldDatabase.close();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
      'appThemeSeedIndex': 2,
      'taskNotificationsEnabled': true,
      'taskNotificationLeadMinutes': 30,
      'reminderPresets': ['preset'],
      'notificationInbox': ['message'],
      'pendingNotificationInbox': ['pending'],
    });

    final preferences = LocalPreferences.instance;
    try {
      final database = await Db.instance;
      final oldHistory = (await Db.all('task_history')).single;
      expect(templateSessionsFromRecord(oldHistory), hasLength(1));
      expect(await database.query('schedule_sessions'), isEmpty);
      final staff = await database.query('staff', orderBy: 'id');
      expect(
          staff.map((row) => row['vassa_mode']), ['ordination_date', 'count']);
      await database.insert('app_meta', {
        'key': 'preference:pendingNotificationInbox',
        'value': '["existing"]',
      });
      expect(await preferences.getInt('appThemeSeedIndex'), 2);
      expect(await preferences.getBool('taskNotificationsEnabled'), true);
      expect(await preferences.getInt('taskNotificationLeadMinutes'), 30);
      expect(await preferences.getStringList('reminderPresets'), ['preset']);
      expect(await preferences.getStringList('notificationInbox'), ['message']);
      expect(await preferences.getStringList('pendingNotificationInbox'),
          ['existing']);
      expect(await preferences.getInt('missing'), isNull);

      await preferences.setInt('appThemeSeedIndex', 3);
      await preferences.setBool('taskNotificationsEnabled', false);
      await preferences.setStringList('notificationInbox', ['new']);
      final rows = await database.query('app_meta');
      final values = {for (final row in rows) row['key']: row['value']};
      expect(values['preferences_migrated'], '1');
      expect(values['preference:appThemeSeedIndex'], '3');
      expect(values['preference:taskNotificationsEnabled'], 'false');
      expect(values['preference:notificationInbox'], '["new"]');

      await preferences.setStringList('notificationInbox', [
        '{"id":"1","isRead":false}',
        '{"id":"2","isRead":false}',
      ]);
      final notifications = NotificationService.instance;
      await notifications.markAllInboxEntriesRead();
      expect((await notifications.loadInbox()).every((item) => item['isRead']),
          isTrue);
      expect(notifications.inboxCount.value, 0);
      await notifications.deleteInboxEntries({'1'});
      expect(
          (await notifications.loadInbox()).map((item) => item['id']), ['2']);
    } finally {
      await (await Db.instance).close();
      await directory.delete(recursive: true);
    }
  });
}
