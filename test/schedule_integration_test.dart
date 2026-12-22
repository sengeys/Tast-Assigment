import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task_assignment/core/khmer.dart';
import 'package:task_assignment/core/template_schedule.dart';
import 'package:task_assignment/data/db.dart';
import 'package:task_assignment/data/local_preferences.dart';
import 'package:task_assignment/services/notification_service.dart';
import 'package:task_assignment/screens/stats_screen.dart';
import 'package:task_assignment/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'schedules persist, detect later conflicts and notify each session',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const timezoneChannel = MethodChannel('flutter_timezone');
      const notificationChannel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(
        timezoneChannel,
        (call) async => 'UTC',
      );
      messenger.setMockMethodCallHandler(notificationChannel, (call) async {
        calls.add(call);
        if (call.method == 'initialize' ||
            call.method == 'canScheduleExactNotifications') {
          return true;
        }
        return null;
      });

      await tester.runAsync(() async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        final directory = await Directory.systemTemp.createTemp(
          'task_schedule_test_',
        );
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
        await databaseFactory.setDatabasesPath(directory.path);
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        final database = await Db.instance;
        final now = DateTime.now();
        final day = DateTime(now.year, now.month + 2, 0);
        final sessions = [
          TemplateSession(
            date: DateTime(day.year, day.month, day.day),
            start: const TimeOfDay(hour: 9, minute: 0),
            end: const TimeOfDay(hour: 10, minute: 0),
          ),
          TemplateSession(
            date: DateTime(day.year, day.month, day.day + 1),
            start: const TimeOfDay(hour: 15, minute: 0),
            end: const TimeOfDay(hour: 16, minute: 0),
          ),
        ];
        final state = AppState();
        try {
          final templateId = await Db.saveTemplate({
            'title': 'Multi-day festival',
            'task_date': sessions.first.toMap()['date'],
            'start_time': '09:00',
            'end_time': '10:00',
            'is_temporary': 0,
            'leader_id': 1,
          }, sessions);
          await state.load();
          final template = state.templates.singleWhere(
            (t) => t['id'] == templateId,
          );
          expect(templateSessionsFromRecord(template), sessions);
          state.startFromTemplate(template);
          state.selected.add(1);
          expect(await state.copyAndSave(), isTrue);
          final history = state.history.single;
          expect(templateSessionsFromRecord(history), sessions);
          expect((history['message'] as String), contains('កាលវិភាគ'));

          state.startFromTemplate(null);
          state.date = sessions.last.date;
          state.start = const TimeOfDay(hour: 15, minute: 30);
          state.end = const TimeOfDay(hour: 16, minute: 30);
          state.leaderId = 1;
          state.selected.add(1);
          expect(await state.findLeaderConflicts(), isNotEmpty);
          expect(await state.findConflicts(), isNotEmpty);
          await state.refreshBusyStaffIds();
          expect(state.busyStaffIds, contains(1));
          await state.startEdit(history);
          expect(await state.findConflicts(), isEmpty);
          expect(state.draftSessions, sessions);
          state.setScheduledSessions([
            sessions.first,
            TemplateSession(
              date: sessions.first.date,
              start: const TimeOfDay(hour: 9, minute: 30),
              end: const TimeOfDay(hour: 10, minute: 30),
            ),
          ]);
          expect(await state.copyAndSave(), isFalse);
          expect(
            templateSessionsFromRecord((await Db.all('task_history')).single),
            sessions,
          );
          state.setScheduledSessions(sessions);
          expect(await state.copyAndSave(), isTrue);
          expect(templateSessionsFromRecord(state.history.single), sessions);
          expect(
            await database.query('schedule_sessions',
                where: 'owner_type = ? AND owner_id = ?',
                whereArgs: ['history', history['id']]),
            hasLength(2),
          );

          await tester.pumpWidget(
            ChangeNotifierProvider.value(
              value: state,
              child: const MaterialApp(home: StatsScreen()),
            ),
          );
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          await tester.tap(find.text('ទាំងអស់').first);
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          final totalColumn = find
              .ancestor(
                of: find.text('ចំនួនបុណ្យ (សរុប)'),
                matching: find.byType(Column),
              )
              .first;
          expect(
            find.descendant(of: totalColumn, matching: find.text('១')),
            findsOneWidget,
          );
          await tester.tap(find.text('ប្រចាំខែ'));
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          for (var month = 0; month < 2; month++) {
            await tester.tap(find.byIcon(Icons.chevron_right).first);
            for (var i = 0; i < 30; i++) {
              await tester.pump(const Duration(milliseconds: 50));
              await Future<void>.delayed(const Duration(milliseconds: 10));
            }
          }
          expect(
            find.descendant(of: totalColumn, matching: find.text('១')),
            findsOneWidget,
          );
          await tester.pumpWidget(const SizedBox.shrink());

          final temporaryId = await Db.saveTemplate({
            'title': 'Temporary schedule',
            'task_date': sessions.first.toMap()['date'],
            'start_time': '09:00',
            'end_time': '10:00',
            'is_temporary': 1,
            'reminder_preset_id': 'evening',
          }, sessions);
          await LocalPreferences.instance.setBool(
            'taskNotificationsEnabled',
            true,
          );
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          AndroidFlutterLocalNotificationsPlugin.registerWith();
          await NotificationService.instance.rescheduleAll();
          final scheduled = calls
              .where((call) => call.method == 'zonedSchedule')
              .toList();
          expect(scheduled, hasLength(6));
          final args = scheduled
              .map((call) => Map<Object?, Object?>.from(call.arguments as Map))
              .toList();
          expect(args.map((a) => a['id']).toSet(), hasLength(6));
          expect(args.map((a) => a['payload']).toSet(), hasLength(4));
          final laterSessionId =
              (state.history.single['schedule_sessions'] as List).last['id'];
          final later = args.firstWhere(
            (a) => a['payload'] == '${history['id']}|$laterSessionId',
          );
          await messenger.handlePlatformMessage(
            notificationChannel.name,
            notificationChannel.codec.encodeMethodCall(
              MethodCall('didReceiveNotificationResponse', {
                'notificationId': later['id'],
                'actionId': null,
                'input': null,
                'payload': later['payload'],
                'notificationResponseType': 0,
              }),
            ),
            (_) {},
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
          final inbox = await NotificationService.instance.loadInbox();
          expect(
            inbox.any(
              (entry) => (entry['body'] as String).contains(
                khDate(sessions.last.date),
              ),
            ),
            isTrue,
          );
          await Db.deleteHistory(history['id'] as int);
          await Db.deleteMany('templates', {templateId, temporaryId});
          expect(await database.query('schedule_sessions'), isEmpty);
        } finally {
          debugDefaultTargetPlatformOverride = null;
          state.dispose();
          await database.close();
          await directory.delete(recursive: true);
        }
      });
      messenger.setMockMethodCallHandler(timezoneChannel, null);
      messenger.setMockMethodCallHandler(notificationChannel, null);
    },
  );
}
