import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:arogya/main.dart';
import 'package:arogya/services/mock_data_service.dart';

void main() {
  testWidgets('Scan, connect, save a named simulation and manage history', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ArogyaApp(preferences: prefs));
    expect(find.text('Arogya'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan for Devices'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connect'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(MockDataService(prefs).shouldResume, isTrue);
    await tester.tap(find.text('Alcohol'));
    await tester.pumpAndSettle();
    expect(find.text('CONTAMINATED'), findsOneWidget);
    await tester.tap(find.text('Save inspection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Kitchen');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(MockDataService(prefs).history.first.sampleLabel, 'Kitchen');
    await tester.tap(find.byTooltip('Test history'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'kit');
    await tester.pumpAndSettle();
    expect(find.text('Kitchen'), findsOneWidget);
    await tester.tap(find.text('Safe'));
    await tester.pumpAndSettle();
    expect(find.text('Kitchen'), findsNothing);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete inspection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(MockDataService(prefs).history.length, 3);
    await tester.pumpWidget(const SizedBox());
  });
}
