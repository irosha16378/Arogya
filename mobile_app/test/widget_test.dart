import 'package:flutter_test/flutter_test.dart';

import 'package:arogya/main.dart';

void main() {
  testWidgets('Arogya splash screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const ArogyaApp());

    expect(find.text('Arogya'), findsOneWidget);
    expect(find.text('Smart Liquid & Food Quality Inspector'), findsOneWidget);
  });
}
