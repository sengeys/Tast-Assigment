import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_assignment/screens/details_screen.dart';
import 'package:task_assignment/screens/template_edit_screen.dart';
import 'package:task_assignment/state/app_state.dart';
import 'package:task_assignment/widgets/app_dropdown_button_form_field.dart';

void main() {
  testWidgets('dropdowns use the same default field styles', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppDropdownButtonFormField<String>(
                searchable: true,
                searchLabel: (value) => value ?? '',
                decoration: const InputDecoration(labelText: 'Name'),
                items: const [],
                onChanged: (_) {},
              ),
              AppDropdownButtonFormField<int>(
                searchable: true,
                searchLabel: (value) => value?.toString() ?? '',
                decoration: const InputDecoration(labelText: 'Leader'),
                items: const [],
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields[0].decoration!.labelStyle, fields[1].decoration!.labelStyle);
    expect(fields[0].decoration!.hintStyle, fields[1].decoration!.hintStyle);
    expect(fields[0].decoration!.border, isA<OutlineInputBorder>());
    expect(fields[1].decoration!.border, isA<OutlineInputBorder>());
  });

  testWidgets('details require a festival name before continuing', (
    tester,
  ) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: DetailsScreen()),
      ),
    );

    await tester.ensureVisible(find.text('បន្ទាប់: ជ្រើសរើសព្រះសង្ឃ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('បន្ទាប់: ជ្រើសរើសព្រះសង្ឃ'));
    await tester.pump();
    expect(find.text('សូមជ្រើសរើស ឬបន្ថែមឈ្មោះបុណ្យ'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('template save requires a festival name', (tester) async {
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const MaterialApp(home: TemplateEditScreen()),
      ),
    );

    await tester.tap(find.byTooltip('រក្សាទុក'));
    await tester.pump();
    expect(find.text('សូមជ្រើសរើស ឬបន្ថែមឈ្មោះបុណ្យ'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}
