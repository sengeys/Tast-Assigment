import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_assignment/widgets/app_text_icon_button.dart';

void main() {
  testWidgets('button displays its label and icon and invokes the callback', (
    tester,
  ) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppTextIconButton(
            icon: Icons.edit_calendar_outlined,
            label: 'Add schedule',
            onPressed: () => pressed = true,
          ),
        ),
      ),
    );

    expect(find.text('Add schedule'), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(Icons.edit_calendar_outlined));
    expect(icon.size, 22);
    await tester.tap(find.text('Add schedule'));
    expect(pressed, isTrue);
  });
}
