import 'package:cyclecare/features/app/tab_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a tab waits for its first visit and then stays', (tester) async {
    Widget tab({required bool inView}) => MaterialApp(
      home: Offstage(
        offstage: !inView,
        child: TickerMode(
          enabled: inView,
          child: const TabGate(child: Text('Page')),
        ),
      ),
    );
    final page = find.text('Page', skipOffstage: false);
    await tester.pumpWidget(tab(inView: false));
    await tester.pump(const Duration(seconds: 10));
    expect(page, findsNothing);
    await tester.pumpWidget(tab(inView: true));
    expect(page, findsOneWidget);
    await tester.pumpWidget(tab(inView: false));
    expect(page, findsOneWidget);
  });
}
