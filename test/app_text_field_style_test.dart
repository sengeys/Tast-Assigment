import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_assignment/widgets/app_text_field.dart';

void main() {
  testWidgets('text and form fields share default decorations', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppTextField(
                decoration: InputDecoration(
                  labelText: 'Note',
                  hintText: 'Hint',
                ),
              ),
              AppTextFormField(
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: 'Hint',
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final textField = tester.widget<TextField>(find.byType(TextField).first);
    final formField = tester.widget<TextField>(find.byType(TextField).last);
    expect(textField.decoration!.border, isA<OutlineInputBorder>());
    expect(formField.decoration!.border, isA<OutlineInputBorder>());
    expect(textField.decoration!.labelStyle, formField.decoration!.labelStyle);
    expect(textField.decoration!.hintStyle, formField.decoration!.hintStyle);
    expect(textField.decoration!.hintText, 'Hint');
    expect(formField.decoration!.labelText, 'Name');
  });

  testWidgets('explicit text field decoration overrides defaults', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppTextField(
            decoration: InputDecoration(
              border: InputBorder.none,
              hintStyle: TextStyle(color: Colors.red),
            ),
          ),
        ),
      ),
    );

    final decoration = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!;
    expect(decoration.border, InputBorder.none);
    expect(decoration.hintStyle!.color, Colors.red);
  });
}
