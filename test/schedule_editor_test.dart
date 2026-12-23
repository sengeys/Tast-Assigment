import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_assignment/core/template_schedule.dart';
import 'package:task_assignment/widgets/app_date_picker_tile.dart';
import 'package:task_assignment/widgets/app_time_picker_tile.dart';
import 'package:task_assignment/widgets/schedule_editor.dart';

void main() {
  testWidgets('requires every added session to have times', (tester) async {
    List<TemplateSession>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showScheduleEditor(
                  context,
                  sessions: [],
                  date: DateTime(2026, 12, 22),
                  start: const TimeOfDay(hour: 9, minute: 0),
                  end: const TimeOfDay(hour: 10, minute: 0),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('បន្ថែមថ្ងៃ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('រក្សាទុកកាលវិភាគ'));
    await tester.pump();
    expect(result, isNull);
    expect(
      find.text('សូមជ្រើសរើសម៉ោងចាប់ផ្តើម និងម៉ោងបញ្ចប់គ្រប់វេន'),
      findsOneWidget,
    );
    expect(find.byTooltip('លុបថ្ងៃនេះ'), findsWidgets);
    await tester.ensureVisible(find.byTooltip('លុបថ្ងៃនេះ').last);
    await tester.tap(find.byTooltip('លុបថ្ងៃនេះ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('រក្សាទុកកាលវិភាគ'));
    await tester.pumpAndSettle();
    expect(result, hasLength(1));
    expect(result!.single.date, DateTime(2026, 12, 22));
  });

  testWidgets('rejects overlapping sessions on the same day', (tester) async {
    final date = DateTime(2026, 12, 22);
    final sessions = [
      TemplateSession(
        date: date,
        start: const TimeOfDay(hour: 9, minute: 0),
        end: const TimeOfDay(hour: 10, minute: 0),
      ),
      TemplateSession(
        date: date,
        start: const TimeOfDay(hour: 9, minute: 30),
        end: const TimeOfDay(hour: 11, minute: 0),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showScheduleEditor(context, sessions: sessions, date: date),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('រក្សាទុកកាលវិភាគ'));
    await tester.pump();
    expect(find.text('វេនទាំងនេះមានម៉ោងជាន់គ្នា'), findsOneWidget);
  });

  testWidgets('shared pickers update times and reject duplicate dates', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showScheduleEditor(
                context,
                sessions: [],
                date: DateTime(2026, 12, 22),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AppTimePickerTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('០៧:០០ ព្រឹក'), findsOneWidget);

    await tester.ensureVisible(find.text('បន្ថែមថ្ងៃ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('បន្ថែមថ្ងៃ'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(AppDatePickerTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppDatePickerTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('23').last);
    await tester.tap(find.text('OK'));
    await tester.pump();

    expect(find.text('កាលបរិច្ឆេទនេះមានក្នុងបញ្ជីរួចហើយ'), findsOneWidget);
    expect(find.byType(AppDatePickerTile), findsNWidgets(2));
  });
}
