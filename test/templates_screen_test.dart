import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_assignment/screens/templates_screen.dart';
import 'package:task_assignment/screens/template_edit_screen.dart';
import 'package:task_assignment/state/app_state.dart';

void main() {
  testWidgets('lists newest templates first by creation id', (tester) async {
    final state = AppState()
      ..templates = [
        {'id': 2, 'title': 'Older template', 'is_temporary': 1, 'archived': 0},
        {'id': 9, 'title': 'Newer template', 'is_temporary': 1, 'archived': 0},
      ];

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: TemplatesScreen()),
      ),
    );

    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map(
          (tile) =>
              ((tile.title as Row).children.first as Expanded).child as Text,
        )
        .map((title) => title.textSpan!.toPlainText())
        .map((title) => title.split(' • ').first)
        .toList();

    expect(titles, ['Newer template', 'Older template']);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('creation time button appears for each template category', (
    tester,
  ) async {
    final state = AppState()
      ..templates = [
        {
          'id': 1,
          'title': 'Temporary',
          'is_temporary': 1,
          'archived': 0,
          'created_at': '2026-12-23T17:27:00',
        },
        {'id': 2, 'title': 'Legacy', 'is_temporary': 1, 'archived': 0},
        {
          'id': 5,
          'title': 'Invalid date',
          'is_temporary': 1,
          'archived': 0,
          'created_at': 'invalid',
        },
        {
          'id': 3,
          'title': 'Permanent',
          'is_temporary': 0,
          'archived': 0,
          'created_at': '2025-11-22T09:30:00',
        },
        {
          'id': 4,
          'title': 'Archived',
          'is_temporary': 1,
          'archived': 1,
          'created_at': '2024-10-21T08:15:00',
        },
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: TemplatesScreen()),
      ),
    );

    Future<void> checkDate(String date) async {
      expect(find.byType(PopupMenuButton<void>), findsOneWidget);
      await tester.tap(find.byType(PopupMenuButton<void>));
      await tester.pumpAndSettle();
      expect(find.text(date), findsOneWidget);
      await tester.tap(find.text(date));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Legacy'), findsOneWidget);
    await checkDate('23/12/2026, 5:27 PM');
    await tester.tap(find.text('អចិន្ត្រៃយ៍'));
    await tester.pumpAndSettle();
    await checkDate('22/11/2025, 9:30 AM');
    await tester.tap(find.text('បានប្រើរួច'));
    await tester.pumpAndSettle();
    await checkDate('21/10/2024, 8:15 AM');

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('template creation time updates while the screen is open', (
    tester,
  ) async {
    final state = AppState()
      ..templates = [
        {
          'id': 1,
          'title': 'Recent',
          'is_temporary': 1,
          'archived': 0,
          'created_at': DateTime.now()
              .subtract(const Duration(seconds: 58))
              .toIso8601String(),
        },
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: TemplatesScreen()),
      ),
    );

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2500)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1m ago'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('new template title can be created through searchable field', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: TemplateEditScreen()),
      ),
    );
    final titleField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'ឈ្មោះបុណ្យ',
    );
    await tester.tap(titleField);
    await tester.enterText(titleField, 'New festival');
    await tester.pumpAndSettle();
    await tester.tap(find.text('បន្ថែម "New festival"'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(titleField).controller!.text,
      'New festival',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('new places can be added from the template dropdown', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: TemplateEditScreen()),
      ),
    );

    final placeField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'ទីតាំង',
    );
    await tester.ensureVisible(placeField);
    await tester.pumpAndSettle();
    await tester.tap(placeField);
    await tester.enterText(placeField, 'New place');
    await tester.pumpAndSettle();

    expect(find.text('បន្ថែម "New place"'), findsOneWidget);
    expect(find.byTooltip('បន្ថែមទីតាំងថ្មី'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}
