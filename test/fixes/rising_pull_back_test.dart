// Review 3.1, finding 19: once a pull on the log's list has begun, moving the
// finger back up gives the list the finger again.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/tracking/presentation/log_day_page.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  Future<void> frames(WidgetTester tester, [int count = 14]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Finder list() => find
      .descendant(
        of: find.byType(LogDayPage),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      )
      .first;

  testWidgets('down then up in one touch scrolls the list again', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(tester, route: '/log', prefs: ShotSeed.typical());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 8));
    });
    double up() =>
        ModalRoute.of(tester.element(find.byType(LogScreen)))!.animation!.value;
    expect(up(), 1);
    final position = tester.state<ScrollableState>(list()).position;
    expect(position.pixels, 0);

    var ms = 0;
    Duration at() => Duration(milliseconds: ms += 16);
    final finger = await tester.startGesture(tester.getCenter(list()));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, 10), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(up(), lessThan(1));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -20), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    // The screen is back up, and the rest of the movement scrolled the list.
    expect(up(), 1);
    expect(position.pixels, greaterThan(300));
    await finger.up(timeStamp: at());
    await frames(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    expect((container.read(appRouterProvider) as AppRouter).topPath, '/log');
    expect(find.byType(LogScreen), findsOneWidget);
    // The fling upward carried the list on.
    expect(position.pixels, greaterThan(340));
  });
}
