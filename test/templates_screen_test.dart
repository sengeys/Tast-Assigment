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
        .map((tile) => (tile.title as Text).textSpan!.toPlainText())
        .map((title) => title.split(' • ').first)
        .toList();

    expect(titles, ['Newer template', 'Older template']);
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
