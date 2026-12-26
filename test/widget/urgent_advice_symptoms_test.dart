import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/pet/presentation/check_in_card.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/log_day_page.dart';
import 'package:cyclecare/features/tracking/presentation/log_search_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';

// Review 3.1, finding 1: a symptom and its strength reach the advice, from
// the log and from Home, when someone may be pregnant.
void main() {
  Finder key(String value) => find.byKey(ValueKey(value));
  const screen = Size(390, 844);
  final pregnancy = urgentAdvice(UrgentReason.pregnancy).title;
  final today = ShotSeed.today;

  Map<String, Object> pregnant({List<DailyLog> logs = const []}) => homeSeed(
    cycleDay: 10 * 7,
    goal: TrackingGoal.pregnancy,
    logs: logs,
    extra: {
      'cc.preg.active': true,
      'cc.preg.dueDate': addCalendarDays(today, 280 - 70).toIso8601String(),
      'cc.preg.dating': 'lastPeriod',
      'cc.preg.datingDate': addCalendarDays(today, -70).toIso8601String(),
    },
  );

  CycleTrackerState stored(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(CycleCareApp)),
  ).read(cycleTrackerControllerProvider).requireValue;

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 7));
  }

  void expectInView(WidgetTester tester, String title, {Finder? within}) {
    final found = within == null
        ? find.text(title)
        : find.descendant(of: within, matching: find.text(title));
    expect(found, findsOneWidget);
    final rect = tester.getRect(found);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThan(screen.height));
  }

  testWidgets('strong cramps in pregnancy, from the log, show the advice '
      'beside them', (tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.log,
      prefs: pregnant(),
      height: screen.height,
    );
    final cramps = key('log-option-symptomsBody-Cramps');
    await tester.scrollUntilVisible(
      cramps,
      150,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .first,
    );
    await settleShot(tester);
    // Recorded, then light, medium and strong.
    for (var i = 0; i < 4; i++) {
      await tester.ensureVisible(cramps);
      await tester.tap(cramps);
      await settleShot(tester);
    }
    expectInView(tester, pregnancy, within: find.byType(LogDayPage));
    await close(tester);
  });

  testWidgets(
    'the bleeding symptom in pregnancy, from Home, shows the advice',
    (tester) async {
      await tester.runAsync(loadShotFonts);
      // Logged before, so Home offers it in one tap.
      final before = [
        for (final days in [3, 5, 8])
          DailyLog(
            date: addCalendarDays(today, -days),
            symptoms: const ['Bleeding'],
          ),
      ];
      await pumpShotApp(
        tester,
        route: AppRoutes.home,
        prefs: pregnant(logs: before),
        height: screen.height,
      );
      await tester.scrollUntilVisible(
        key('quick-Bleeding'),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('home')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(key('quick-Bleeding'));
      await settleShot(tester);
      await tester.tap(key('quick-Bleeding'));
      await settleShot(tester);
      expect(stored(tester).logFor(today)?.symptoms, ['Bleeding']);
      expectInView(tester, pregnancy);
      await close(tester);
    },
  );

  testWidgets(
    'bleeding found in the log search shows the advice in the sheet',
    (tester) async {
      await tester.runAsync(loadShotFonts);
      await pumpShotScreen(
        tester,
        Scaffold(
          body: SingleChildScrollView(child: LogSearchPanel(day: today)),
        ),
        prefs: pregnant(),
        height: 1600,
      );
      await tester.enterText(
        find.byKey(const ValueKey('log-search-field')),
        'Bleeding',
      );
      await settleShot(tester);
      final hit = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('log-hit-') &&
            (w.key! as ValueKey<String>).value.endsWith('|Bleeding'),
      );
      expect(hit, findsOneWidget);
      await tester.tap(hit);
      await settleShot(tester);
      expect(find.text(pregnancy), findsOneWidget);
      await close(tester);
    },
  );

  testWidgets('the companion check-in shows the advice for the day', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotScreen(
      tester,
      const Scaffold(body: SingleChildScrollView(child: CheckInCard())),
      prefs: pregnant(
        logs: [
          DailyLog(date: today, symptoms: const ['Spotting']),
        ],
      ),
      height: 1600,
    );
    expect(find.text(pregnancy), findsOneWidget);
    await close(tester);
  });
}
