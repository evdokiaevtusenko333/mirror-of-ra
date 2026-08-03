// Smoke test for Book of Scarab — verifies that bootstrap starts with a loader.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:book_of_scarab/main.dart';

void main() {
  testWidgets('App boots with the bootstrap loader', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(BookOfScarabApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);
    expect(find.text('Book of Scarab'), findsNothing);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
