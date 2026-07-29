// Smoke test for MirrorOfRa — verifies the app boots on the Loader screen
// without throwing during the import graph / first frame.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mirror_of_ra/main.dart';

void main() {
  testWidgets('App boots and shows the brand title', (WidgetTester tester) async {
    await tester.pumpWidget(const MirrorOfRaApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('MIRROR OF RA'), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
