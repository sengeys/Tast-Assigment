import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:task_assignment/screens/about_screen.dart';

void main() {
  testWidgets('shows the installed app version and build number', (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Test',
      packageName: 'example.test',
      version: '1.2.3',
      buildNumber: '45',
      buildSignature: '',
    );

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Version 1.2.3+45'), findsOneWidget);
  });
}
