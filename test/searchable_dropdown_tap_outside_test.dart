import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_assignment/widgets/app_dropdown_button_form_field.dart';

void main() {
  testWidgets('first outside tap dismisses search focus only', (tester) async {
    var outsideTapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 250,
                child: AppDropdownButtonFormField<String>(
                  searchable: true,
                  searchLabel: (value) => value ?? '',
                  items: const [
                    DropdownMenuItem(value: 'One', child: Text('One')),
                  ],
                  onChanged: (_) {},
                ),
              ),
              ElevatedButton(
                onPressed: () => outsideTapCount++,
                child: const Text('Time'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.text('Time'));
    await tester.pump();
    expect(outsideTapCount, 0);

    await tester.tap(find.text('Time'));
    await tester.pump();
    expect(outsideTapCount, 1);
  });
}
