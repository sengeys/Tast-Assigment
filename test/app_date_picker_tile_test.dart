import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_assignment/widgets/app_date_picker_tile.dart';

void main() {
  testWidgets('empty date uses the shared placeholder and style', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppDatePickerTile(date: null, onChanged: (_) {})),
      ),
    );

    expect(find.text('—, —/—/—'), findsOneWidget);
    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.tileColor, Colors.white);
    expect(tile.titleTextStyle!.fontSize, 16);
    expect(tile.shape, isA<RoundedRectangleBorder>());
  });

  testWidgets('date tile is compact and keeps a usable tap target', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppDatePickerTile(
                date: DateTime(2026, 12, 23),
                onChanged: (_) {},
                trailing: IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
              const ListTile(
                leading: Icon(Icons.calendar_today, size: 22),
                title: Text('Reference'),
              ),
            ],
          ),
        ),
      ),
    );

    final dateHeight = tester.getSize(find.byType(AppDatePickerTile)).height;
    final referenceHeight = tester
        .getSize(find.widgetWithText(ListTile, 'Reference'))
        .height;
    expect(dateHeight, lessThan(referenceHeight));
    expect(dateHeight, greaterThanOrEqualTo(48));
  });

  testWidgets('date picker reports selection and ignores cancellation', (
    tester,
  ) async {
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppDatePickerTile(
            date: DateTime(2026, 12, 23),
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );

    expect(find.text('ពុធ, ២៣/១២/២០២៦'), findsOneWidget);
    await tester.tap(find.byType(AppDatePickerTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('24').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(selected, DateTime(2026, 12, 24));

    selected = null;
    await tester.tap(find.byType(AppDatePickerTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
  });
}
