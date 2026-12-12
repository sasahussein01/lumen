import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('trivial', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: Text('hello'))),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/trivial.png'),
    );
  });
}
