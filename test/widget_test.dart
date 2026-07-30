// Smoke test for Mirror of Ra — verifies the app boots on the business-flow
// loader while the mounted local game remains visually hidden.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:book_of_ra/main.dart';

void main() {
  testWidgets('App boots with the local game hidden', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(BookOfRaApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);
    expect(find.text('Mirror of Ra'), findsNothing);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
