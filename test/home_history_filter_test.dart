import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_assignment/screens/home_screen.dart';
import 'package:task_assignment/state/app_state.dart';

void main() {
  testWidgets('history filters show only the selected status', (tester) async {
    final tomorrow = DateTime.now().add(const Duration(days: 2));
    final yesterday = DateTime.now().subtract(const Duration(days: 2));
    String date(DateTime value) =>
        '${value.year}-${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';

    final state = AppState()
      ..history = [
        {'id': 1, 'title': 'Upcoming', 'task_date': date(tomorrow)},
        {'id': 2, 'title': 'Completed', 'task_date': date(yesterday)},
      ];
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.textContaining('Upcoming'), findsOneWidget);
    expect(find.textContaining('Completed'), findsOneWidget);
    await tester.tap(find.textContaining('កំពុងត្រៀម'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Upcoming'), findsOneWidget);
    expect(find.textContaining('Completed'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}
