// Found while sweeping after review 3.1: at its lower stop a sheet took every
// upward movement until the finger lifted, even once it was fully open, so the
// list in it could not scroll in the same touch.

import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('from the lower stop, one long drag up opens, then scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppPalette.pinkRose.seed),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppSheet<void>(
                context: context,
                title: 'Notes',
                startsHalf: true,
                child: const SizedBox(width: double.infinity, height: 2000),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    double top() => tester.getTopLeft(find.text('Notes')).dy;
    expect(top(), greaterThan(844 * 0.4));
    final list = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(SheetScaffold),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    var ms = 0;
    Duration at() => Duration(milliseconds: ms += 16);
    final finger = await tester.startGesture(const Offset(195, 600));
    for (var i = 0; i < 35; i++) {
      await finger.moveBy(const Offset(0, -20), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(top(), lessThan(844 * 0.2));
    expect(list.pixels, greaterThan(100));
    await finger.up(timeStamp: at());
    await tester.pumpAndSettle();
    expect(top(), lessThan(844 * 0.2));
    expect(find.text('Notes'), findsOneWidget);
  });
}
