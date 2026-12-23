import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_assignment/core/template_schedule.dart';
import 'package:task_assignment/widgets/app_schedule_tiles.dart';
import 'package:task_assignment/widgets/app_time_picker_tile.dart';

void main() {
  testWidgets('time picker shows the default and returns the selected time', (
    tester,
  ) async {
    TimeOfDay? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppTimePickerTile(
            label: 'Start',
            time: null,
            onChanged: (time) => selected = time,
          ),
        ),
      ),
    );

    expect(find.text('—'), findsOneWidget);
    await tester.tap(find.byType(AppTimePickerTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(selected, const TimeOfDay(hour: 7, minute: 0));

    selected = null;
    await tester.tap(find.byType(AppTimePickerTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
  });

  testWidgets('schedule session displays its date and time range', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppScheduleSessionTile(
            session: TemplateSession(
              date: DateTime(2026, 12, 23),
              start: const TimeOfDay(hour: 7, minute: 0),
              end: const TimeOfDay(hour: 9, minute: 30),
            ),
          ),
        ),
      ),
    );

    expect(find.text('ពុធ, ២៣/១២/២០២៦'), findsOneWidget);
    expect(find.text('០៧:០០ ព្រឹក - ០៩:៣០ ព្រឹក'), findsOneWidget);
  });
}
