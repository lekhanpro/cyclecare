// Found while building the website's copy of the reader: after words about
// ending a life the card showed the right help, then listed those same words
// as "Not understood".

import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  testWidgets('a crisis is answered with help and nothing else', (
    tester,
  ) async {
    seed();
    final world = TestWorld(DateTime(2026, 12, 26, 10));
    await pumpScreen(tester, world.container(), const QuickWordsScreen());
    final box = find.byType(TextField).first;

    await tester.enterText(box, 'went to the market');
    await tester.pumpAndSettle();
    expect(find.text('Not understood'), findsOneWidget);

    await tester.enterText(box, 'I want to die');
    await tester.pumpAndSettle();
    expect(find.text('Please talk to someone now'), findsOneWidget);
    expect(find.text('Not understood'), findsNothing);
  });
}
