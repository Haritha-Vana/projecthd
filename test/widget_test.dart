import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projecthd/main.dart';

void main() {
  testWidgets('App builds without errors', (WidgetTester tester) async {
    // Build the main app
    await tester.pumpWidget(const MyApp());

    // Verify that the app renders something on screen
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
