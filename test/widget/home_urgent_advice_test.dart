import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/week_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';

// Review 3.1, finding 0 (and 2 from Home): advice for what Home's quick picks
// record is seen at once, for the chosen day, on every Home page.
void main() {
  Finder key(String value) => find.byKey(ValueKey(value));
  const screen = Size(390, 844);
  final heavy = urgentAdvice(UrgentReason.heavyBleeding).title;
  final pregnancy = urgentAdvice(UrgentReason.pregnancy).title;

  Future<void> pump(WidgetTester tester, Map<String, Object> prefs) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      prefs: prefs,
      height: screen.height,
    );
  }

  CycleTrackerState stored(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(CycleCareApp)),
  ).read(cycleTrackerControllerProvider).requireValue;

  Future<void> tapPick(WidgetTester tester, String pick) async {
    // The page is lazy: what is below the first screen is built on the way.
    await tester.scrollUntilVisible(
      key(pick),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const PageStorageKey('home')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(key(pick));
    await settleShot(tester);
    await tester.tap(key(pick));
    await settleShot(tester);
  }

  /// On screen, above the tab bar, whole.
  void expectInView(WidgetTester tester, String title) {
    final found = find.text(title);
    expect(found, findsOneWidget, reason: '$title is drawn once');
    final rect = tester.getRect(found);
    expect(rect.top, greaterThanOrEqualTo(0), reason: '$title is not above');
    expect(
      rect.bottom,
      lessThan(screen.height - 90),
      reason: '$title is not under the tab bar or below the screen',
    );
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 7));
  }

  testWidgets('very heavy bleeding on a past strip day shows advice at once', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 3, recordedDays: 2, ended: false));
    final yesterday = addCalendarDays(ShotSeed.today, -1);
    tester.widget<WeekStrip>(find.byType(WeekStrip)).onSelected(yesterday);
    await settleShot(tester);

    await tapPick(tester, 'quick-flow-veryHeavy');
    expect(stored(tester).logFor(yesterday)?.flow, FlowIntensity.veryHeavy);
    expectInView(tester, heavy);
    await close(tester);
  });

  testWidgets(
    'very heavy bleeding today shows advice under the picks, in view',
    (tester) async {
      await pump(tester, homeSeed(cycleDay: 3, recordedDays: 2, ended: false));
      await tapPick(tester, 'quick-flow-veryHeavy');
      expect(
        stored(tester).logFor(ShotSeed.today)?.flow,
        FlowIntensity.veryHeavy,
      );
      expectInView(tester, heavy);
      // Under the picks, not once more above the rail.
      expect(
        tester.getTopLeft(find.text(heavy)).dy,
        greaterThan(tester.getTopLeft(key('quick-flow-veryHeavy')).dy),
      );
      await close(tester);
    },
  );

  testWidgets('bleeding on the positive-test page shows the pregnancy advice', (
    tester,
  ) async {
    await pump(
      tester,
      homeSeed(
        cycleDay: 3,
        recordedDays: 2,
        ended: false,
        goal: TrackingGoal.tryingToConceive,
        logs: [DailyLog(date: ShotSeed.today, pregnancyTest: 'Positive')],
      ),
    );
    expect(find.text('You logged a positive test'), findsWidgets);
    await tapPick(tester, 'quick-flow-light');
    expectInView(tester, pregnancy);
    await close(tester);
  });

  testWidgets('light bleeding two days after a positive test shows the '
      'pregnancy advice', (tester) async {
    await pump(
      tester,
      homeSeed(
        cycleDay: 29,
        goal: TrackingGoal.tryingToConceive,
        logs: [
          DailyLog(
            date: addCalendarDays(ShotSeed.today, -2),
            pregnancyTest: 'Positive',
          ),
        ],
      ),
    );
    await tapPick(tester, 'quick-flow-light');
    // Bleeding at a time a period is due may ask whether it is one.
    if (find.text('No, just bleeding').evaluate().isNotEmpty) {
      await tester.tap(find.text('No, just bleeding'));
      await settleShot(tester);
    }
    expectInView(tester, pregnancy);
    await close(tester);
  });
}
