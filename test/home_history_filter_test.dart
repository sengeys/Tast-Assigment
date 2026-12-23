import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_assignment/core/relative_time.dart';
import 'package:task_assignment/screens/home_screen.dart';
import 'package:task_assignment/state/app_state.dart';

void main() {
  test('relative time uses complete calendar months and years', () {
    final cases = [
      (
        DateTime.utc(2026, 2, 1, 0, 0, 40),
        DateTime.utc(2026, 2, 1, 0, 1),
        '20s ago',
      ),
      (DateTime.utc(2026, 2, 2), DateTime.utc(2026, 2, 1), '0s ago'),
      (
        DateTime.utc(2026, 1, 31, 17),
        DateTime.utc(2026, 2, 28, 16, 59),
        '3w ago',
      ),
      (DateTime.utc(2026, 1, 31, 17), DateTime.utc(2026, 2, 28, 17), '1mo ago'),
      (
        DateTime.utc(2024, 2, 29, 17),
        DateTime.utc(2025, 2, 28, 16, 59),
        '11mo ago',
      ),
      (DateTime.utc(2024, 2, 29, 17), DateTime.utc(2025, 2, 28, 17), '1y ago'),
      (DateTime.utc(2024, 2, 29, 17), DateTime.utc(2026, 3, 1, 17), '2y ago'),
    ];

    for (final (createdAt, now, expected) in cases) {
      expect(formatRelativeTime(createdAt, now), expected);
    }
  });

  testWidgets('history filters show only the selected status', (tester) async {
    final tomorrow = DateTime.now().add(const Duration(days: 2));
    final yesterday = DateTime.now().subtract(const Duration(days: 2));
    String date(DateTime value) =>
        '${value.year}-${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';

    final state = AppState()
      ..history = [
        {'id': 1, 'title': 'Upcoming', 'task_date': date(tomorrow)},
        {'id': 2, 'title': 'Completed', 'task_date': date(yesterday)},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.textContaining('Upcoming'), findsOneWidget);
    expect(find.textContaining('Completed'), findsOneWidget);
    await tester.tap(find.textContaining('កំពុងត្រៀម'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Upcoming'), findsOneWidget);
    expect(find.textContaining('Completed'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('history subtitle uses a single date and start time line', (
    tester,
  ) async {
    final state = AppState()
      ..history = [
        {
          'id': 1,
          'title': 'First',
          'task_date': '2026-12-23',
          'start_min': 510,
          'end_min': 600,
          'leader': 'ពូ ម៉ៅ',
          'staff_names': 'នៅ យូឡុង, វៀន ចាន់ធឿន, ស៊ន សេងអ៊ី',
        },
        {'id': 2, 'title': 'Second', 'place': 'វត្ត'},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(
      find.text(
        'ពុធ, ២៣/១២/២០២៦ • ០៨:៣០\n'
        'អាចារ្យ ៖ ពូ ម៉ៅ\n'
        'ព្រះសង្ឃ ៖ នៅ យូឡុង, វៀន ចាន់ធឿន, ស៊ន សេងអ៊ី',
      ),
      findsOneWidget,
    );
    expect(find.text('ទីតាំង៖ វត្ត'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('history subtitle matches the displayed scheduled session', (
    tester,
  ) async {
    final state = AppState()
      ..history = [
        {
          'id': 1,
          'title': 'Multiple sessions',
          'task_date': '2000-01-01',
          'start_min': 420,
          'end_min': 480,
          'schedule_sessions': [
            {'date': '2000-01-01', 'start_time': '07:00', 'end_time': '08:00'},
            {'date': '2099-12-23', 'start_time': '15:30', 'end_time': '16:30'},
          ],
        },
        {'id': 2, 'title': 'Earlier month', 'task_date': '2099-11-23'},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('ពុធ, ២៣/១២/២០៩៩ • ១៥:៣០'), findsOneWidget);
    expect(find.text('វិច្ឆិកា, ២០៩៩ (១ បុណ្យ)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('history shows relative creation time without hover popup', (
    tester,
  ) async {
    final now = DateTime.now();
    final state = AppState()
      ..history = [
        {
          'id': 1,
          'title': 'Recent',
          'created_at': now
              .subtract(const Duration(seconds: 36))
              .toIso8601String(),
        },
        {
          'id': 2,
          'title': 'Old',
          'created_at': now.subtract(const Duration(days: 8)).toIso8601String(),
        },
        {
          'id': 3,
          'title': 'Future',
          'created_at': now.add(const Duration(days: 1)).toIso8601String(),
        },
        {'id': 4, 'title': 'Invalid', 'created_at': 'invalid'},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    final secondsLabel = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          RegExp(r'^[1-5][0-9]s ago$').hasMatch(widget.data ?? ''),
    );
    expect(secondsLabel, findsOneWidget);
    expect(find.text('1w ago'), findsOneWidget);
    expect(find.text('0s ago'), findsOneWidget);
    final recent = find.ancestor(
      of: find.text('Recent  •  ០ អង្គ'),
      matching: find.byType(ListTile),
    );
    final label = find.descendant(of: recent, matching: secondsLabel);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(label));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PopupMenuItem<void>), findsNothing);
    await mouse.removePointer();

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('creation button shows the local date and time when tapped', (
    tester,
  ) async {
    final state = AppState()
      ..history = [
        {'id': 1, 'title': 'Created', 'created_at': '2026-12-23T17:27:00'},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    final button = find.byType(PopupMenuButton<void>);
    final ink = tester.widget<InkWell>(
      find.descendant(of: button, matching: find.byType(InkWell)),
    );
    final container = tester.widget<Container>(
      find.descendant(of: button, matching: find.byType(Container)),
    );
    expect(
      ink.borderRadius,
      (container.decoration! as BoxDecoration).borderRadius,
    );

    expect(find.text('12/23/2026, 5:27 PM'), findsNothing);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('12/23/2026, 5:27 PM'), findsOneWidget);
    final menuMaterial = tester.widget<Material>(
      find
          .ancestor(
            of: find.byType(PopupMenuItem<void>),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material && widget.type == MaterialType.card,
            ),
          )
          .first,
    );
    expect(menuMaterial.clipBehavior, Clip.antiAlias);
    expect(
      (menuMaterial.shape! as RoundedRectangleBorder).borderRadius,
      ink.borderRadius,
    );
    expect(find.text('Created  •  ០ អង្គ'), findsOneWidget);
    await tester.tap(find.text('12/23/2026, 5:27 PM'));
    await tester.pumpAndSettle();
    expect(find.text('12/23/2026, 5:27 PM'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('relative time advances and displays hours and days', (
    tester,
  ) async {
    final state = AppState()
      ..history = [
        {
          'id': 1,
          'title': 'Created',
          'created_at': DateTime.now()
              .subtract(const Duration(days: 2, hours: 2))
              .toIso8601String(),
        },
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    expect(find.text('2d ago'), findsOneWidget);

    state.update(() {
      state.history.first['created_at'] = DateTime.now()
          .subtract(const Duration(hours: 3, minutes: 5))
          .toIso8601String();
    });
    await tester.pump();
    expect(find.text('3h ago'), findsOneWidget);

    state.update(() {
      state.history.first['created_at'] = DateTime.now()
          .subtract(const Duration(days: 45))
          .toIso8601String();
    });
    await tester.pump();
    expect(find.text('1mo ago'), findsOneWidget);

    state.update(() {
      state.history.first['created_at'] = DateTime.now()
          .subtract(const Duration(days: 400))
          .toIso8601String();
    });
    await tester.pump();
    expect(find.text('1y ago'), findsOneWidget);

    state.update(() {
      state.history.first['created_at'] = DateTime.now()
          .subtract(const Duration(seconds: 58))
          .toIso8601String();
    });
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2500)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1m ago'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('history is grouped by assigned month, newest first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState()
      ..history = [
        {'id': 1, 'title': 'Missing'},
        {
          'id': 2,
          'title': 'Old year',
          'task_date': '2025-11-15',
          'created_at': '2027-01-15T12:00:00',
        },
        {
          'id': 3,
          'title': 'November old',
          'task_date': '2026-11-02',
          'created_at': '2026-09-02T12:00:00',
        },
        {
          'id': 4,
          'title': 'December old',
          'task_date': '2026-12-01',
          'created_at': '2026-08-01T12:00:00',
        },
        {
          'id': 5,
          'title': 'December new',
          'task_date': '2026-12-22',
          'created_at': '2026-09-22T12:00:00',
        },
        {
          'id': 6,
          'title': 'November new',
          'task_date': '2026-11-29',
          'created_at': '2026-10-29T12:00:00',
        },
        {'id': 7, 'title': 'Invalid', 'task_date': 'invalid'},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    final orderedLabels = [
      'December new  •  ០ អង្គ',
      'December old  •  ០ អង្គ',
      'វិច្ឆិកា, ២០២៦ (២ បុណ្យ)',
      'November new  •  ០ អង្គ',
      'November old  •  ០ អង្គ',
      'វិច្ឆិកា, ២០២៥ (១ បុណ្យ)',
      'Old year  •  ០ អង្គ',
      'មិនមានថ្ងៃបុណ្យ',
      'Missing  •  ០ អង្គ',
      'Invalid  •  ០ អង្គ',
    ];
    var previousY = -1.0;
    for (final label in orderedLabels) {
      final finder = find.text(label);
      expect(finder, findsOneWidget);
      final y = tester.getTopLeft(finder).dy;
      expect(y, greaterThan(previousY), reason: label);
      previousY = y;
    }
    expect(find.text('ធ្នូ, ២០២៦'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('month dividers follow the selected history filter', (
    tester,
  ) async {
    final state = AppState()
      ..history = [
        {
          'id': 1,
          'title': 'Upcoming newer',
          'task_date': '2099-12-02',
          'created_at': '2026-11-02T12:00:00',
        },
        {
          'id': 2,
          'title': 'Completed older',
          'task_date': '2000-11-02',
          'created_at': '2026-12-02T12:00:00',
        },
        {
          'id': 3,
          'title': 'Upcoming older',
          'task_date': '2099-12-01',
          'created_at': '2026-12-01T12:00:00',
        },
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('វិច្ឆិកា, ២០០០ (១ បុណ្យ)'), findsOneWidget);
    await tester.tap(find.textContaining('កំពុងត្រៀម'));
    await tester.pumpAndSettle();
    expect(find.textContaining('វិច្ឆិកា, ២០០០'), findsNothing);
    expect(find.textContaining('Upcoming newer'), findsOneWidget);
    expect(find.textContaining('Upcoming older'), findsOneWidget);
    expect(find.textContaining('Completed older'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('month count includes history outside the visible viewport', (
    tester,
  ) async {
    final state = AppState()
      ..history = [
        {'id': 1, 'title': 'December', 'task_date': '2099-12-01'},
        for (var i = 0; i < 11; i++)
          {'id': i + 2, 'title': 'November $i', 'task_date': '2099-11-01'},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('វិច្ឆិកា, ២០៩៩ (១១ បុណ្យ)'), findsOneWidget);
    state.update(() => state.history.removeWhere((row) => row['id'] == 12));
    await tester.pump();
    expect(find.text('វិច្ឆិកា, ២០៩៩ (១០ បុណ្យ)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}
