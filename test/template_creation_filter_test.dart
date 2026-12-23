import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_assignment/screens/template_edit_screen.dart';
import 'package:task_assignment/screens/templates_screen.dart';
import 'package:task_assignment/state/app_state.dart';

Future<bool> _createBlankTemplate(
  WidgetTester tester, {
  required bool selectPermanentFilter,
}) async {
  final state = AppState();
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: const MaterialApp(home: TemplatesScreen()),
    ),
  );
  if (selectPermanentFilter) {
    await tester.tap(find.text('អចិន្ត្រៃយ៍'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byType(FloatingActionButton));
  await tester.pumpAndSettle();
  await tester.tap(find.text('បង្កើតថ្មីសុទ្ធ'));
  await tester.pumpAndSettle();

  final initialIsTemporary = tester
      .widget<TemplateEditScreen>(find.byType(TemplateEditScreen))
      .initialIsTemporary;
  expect(find.text('ប្រភេទគំរូ'), findsNothing);
  expect(find.text('—, —/—/—'), findsOneWidget);

  await tester.pumpWidget(const SizedBox.shrink());
  state.dispose();
  return initialIsTemporary;
}

void main() {
  testWidgets('new templates follow the temporary filter', (tester) async {
    expect(
      await _createBlankTemplate(tester, selectPermanentFilter: false),
      isTrue,
    );
  });

  testWidgets('new templates follow the permanent filter', (tester) async {
    expect(
      await _createBlankTemplate(tester, selectPermanentFilter: true),
      isFalse,
    );
  });

  testWidgets('saved template date shows weekday and Khmer digits', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(
          home: TemplateEditScreen(
            template: {'task_date': '2026-12-23', 'is_temporary': 1},
          ),
        ),
      ),
    );

    expect(find.text('ពុធ, ២៣/១២/២០២៦'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('copies from permanent templates start with a blank date', (
    tester,
  ) async {
    for (final initialIsTemporary in [true, false]) {
      final state = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            home: TemplateEditScreen(
              copyFrom: const {'task_date': '2026-12-23', 'is_temporary': 0},
              initialIsTemporary: initialIsTemporary,
            ),
          ),
        ),
      );

      expect(find.text('—, —/—/—'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    }
  });
}
