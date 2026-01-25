// Basic widget test for Drone Controller App

import 'package:flutter_test/flutter_test.dart';

import 'package:con_drone/main.dart';

void main() {
  testWidgets('App launches with mode selection', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that mode selection options are displayed
    expect(find.text('Drone Mode'), findsOneWidget);
    expect(find.text('Controller Mode'), findsOneWidget);
  });
}
