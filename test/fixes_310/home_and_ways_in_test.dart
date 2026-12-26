// Home while private sections are hidden, and pages nothing led to.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/health/presentation/medicines_screen.dart';
import 'package:cyclecare/features/stages/presentation/two_week_wait_screen.dart';
import 'package:cyclecare/features/stages/stage_routes.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('a positive test', () {
    Map<String, Object> seed({required bool test, required bool hidden}) =>
        homeSeed(
          cycleDay: 33,
          goal: TrackingGoal.tryingToConceive,
          logs: [
            // The other is private too, so both days hold as much.
            test
                ? DailyLog(date: ShotSeed.today, pregnancyTest: 'Positive')
                : DailyLog(date: ShotSeed.today, ovulationTest: 'Negative'),
          ],
          extra: {'cc.log.hide_private.v1': hidden},
        );

    testWidgets('leads Home while private sections are shown', (tester) async {
      await openApp(tester, AppRoutes.home, seed(test: true, hidden: false));
      expect(key('cycle-dial-centre'), findsNothing);
      await closeApp(tester);
    });

    testWidgets('hidden, Home is the same as with none logged', (tester) async {
      await openApp(tester, AppRoutes.home, seed(test: false, hidden: true));
      final without = wordsOn(tester);
      expect(key('cycle-dial-centre'), findsOneWidget);
      await closeApp(tester);

      await openApp(tester, AppRoutes.home, seed(test: true, hidden: true));
      expect(key('cycle-dial-centre'), findsOneWidget);
      expect(wordsOn(tester), without);
      await closeApp(tester);
    });
  });

  testWidgets('medicines open from Today with none due', (tester) async {
    await openApp(tester, AppRoutes.home, ShotSeed.empty());
    await tapOn(tester, key('tool-medicines'));
    expect(find.byType(MedicinesScreen), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the two weeks after open from Home, once there is something to '
      'wait for', (tester) async {
    final way = key('go-${StageRoutes.twoWeekWait}');
    await openApp(
      tester,
      AppRoutes.home,
      homeSeed(cycleDay: 20, goal: TrackingGoal.tryingToConceive),
    );
    await tapOn(tester, way);
    expect(find.byType(TwoWeekWaitScreen), findsOneWidget);
    expect(find.text('Waiting to test'), findsOneWidget);
    await closeApp(tester);

    // Not on the day a period began, nor while tests are hidden.
    for (final prefs in [
      homeSeed(cycleDay: 1, goal: TrackingGoal.tryingToConceive),
      homeSeed(
        cycleDay: 20,
        goal: TrackingGoal.tryingToConceive,
        extra: {'cc.log.hide_private.v1': true},
      ),
    ]) {
      await openApp(tester, AppRoutes.home, prefs);
      expect(way, findsNothing);
      await closeApp(tester);
    }
  });
}
