import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../shots/shot_harness.dart';
import '../../support/home_seeds.dart';

/// What Home does, in the real app. The view is tall enough that nothing has to
/// be scrolled to.
void main() {
  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> pump(
    WidgetTester tester,
    Map<String, Object> prefs, {
    double height = 2600,
    double width = 390,
    double textScale = 1,
    bool reducedMotion = true,
  }) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      prefs: prefs,
      height: height,
      width: width,
      textScale: textScale,
      reducedMotion: reducedMotion,
    );
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await settleShot(tester);
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));
  CycleTrackerState stored(WidgetTester tester) =>
      container(tester).read(cycleTrackerControllerProvider).requireValue;

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 7));
  }

  testWidgets('the first screen holds the answer, the action and the log', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 23), height: 844);
    double top(Finder f) => tester.getTopLeft(f.first).dy;
    final order = [
      key('home-date'),
      key('cycle-dial-centre'),
      key('home-period-started'),
      key('home-quick-log'),
    ].map(top).toList();
    for (var i = 1; i < order.length; i++) {
      expect(order[i], greaterThan(order[i - 1]));
    }
    // The bleeding row clears the tab bar without scrolling.
    final flow = tester.getBottomLeft(key('quick-flow-medium')).dy;
    expect(flow, lessThan(844 - 90));
    await close(tester);
  });

  testWidgets('a period starts, counts and ends in one tap each, with undo', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 30));
    final before = stored(tester).periods.length;
    await tap(tester, key('home-period-started'));
    expect(stored(tester).periods, hasLength(before + 1));
    expect(find.text('Day 1'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(stored(tester).periods, hasLength(before));
    expect(find.text('Day 1'), findsNothing);
    await close(tester);
  });

  testWidgets('day three asks, and never starts a second period', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 3));
    final before = stored(tester).periods.length;
    expect(key('home-period-started'), findsNothing);
    await tap(tester, key('home-period-continues'));
    expect(stored(tester).periods, hasLength(before));
    expect(stored(tester).activePeriod!.recordedToday, isTrue);

    await tap(tester, key('home-period-ended'));
    final latest = stored(tester).periods.first;
    expect(calendarDay(latest.endDate!), ShotSeed.today);
    await close(tester);
  });

  testWidgets('an earlier start is two taps away', (tester) async {
    await pump(tester, ShotSeed.empty());
    await tap(tester, key('home-first-period'));
    await tap(tester, find.text('Yesterday'));
    expect(
      calendarDay(stored(tester).periods.single.startDate),
      addCalendarDays(ShotSeed.today, -1),
    );
    await close(tester);
  });

  testWidgets('quick chips save at once and undo only their own change', (
    tester,
  ) async {
    await pump(tester, ShotSeed.typical());
    final today = ShotSeed.today;
    DailyLog? log() => stored(tester).logFor(today);
    expect(log()!.symptoms, ['Bloating']);

    await tap(tester, key('quick-Headache'));
    expect(log()!.symptoms, ['Bloating', 'Headache']);
    await tap(tester, key('quick-flow-spotting'));
    expect(log()!.flow, FlowIntensity.spotting);

    await tap(tester, find.text('Undo'));
    expect(log()!.flow, FlowIntensity.none, reason: 'back to what it was');
    expect(log()!.symptoms, ['Bloating', 'Headache']);
    await close(tester);
  });

  testWidgets('bleeding on a day a period is due starts the period', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 29));
    final before = stored(tester).periods.length;
    await tap(tester, key('quick-flow-heavy'));
    expect(stored(tester).periods, hasLength(before + 1));
    await tap(tester, find.text('Undo'));
    expect(stored(tester).periods, hasLength(before));
    expect(stored(tester).logFor(ShotSeed.today)?.flow, isNull);
    await close(tester);
  });

  testWidgets('late: one plain sentence, and "Not yet" is remembered', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 32));
    expect(find.text('later than expected'), findsOneWidget);
    // Ovulation cannot be placed any more, so no phases are listed.
    expect(key('home-this-cycle'), findsNothing);
    await tap(tester, key('home-not-yet'));
    expect(key('home-not-yet'), findsNothing);
    expect(key('home-period-started'), findsOneWidget);
    await close(tester);
  });

  testWidgets('every phase and window is one tap away', (tester) async {
    await pump(tester, homeSeed(cycleDay: 23), height: 3200);
    expect(key('phase-bar-track'), findsOneWidget);
    expect(key('home-window-Luteal'), findsNothing);
    await tap(tester, find.text('Phases and dates'));
    for (final name in [
      'Menstrual',
      'Follicular',
      'Fertile window',
      'Ovulation',
      'Luteal',
      'PMS window',
    ]) {
      expect(key('home-window-$name'), findsOneWidget, reason: name);
    }
    expect(
      find.descendant(
        of: key('home-window-Menstrual'),
        matching: find.text('Recorded'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: key('home-window-Luteal'),
        matching: find.text('Now'),
      ),
      findsOneWidget,
    );
    await close(tester);
  });

  testWidgets('hiding fertile days hides them everywhere on Home', (
    tester,
  ) async {
    await pump(tester, {
      ...homeSeed(cycleDay: 13),
      'cc.show_fertile': false,
      'cc.show_ovulation': false,
    }, height: 3200);
    await tap(tester, find.text('Phases and dates'));
    expect(key('home-window-Fertile window'), findsNothing);
    expect(key('home-window-Ovulation'), findsNothing);
    expect(key('home-window-Luteal'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('fertile')), findsNothing);
    await close(tester);
  });

  testWidgets('water adds, undoes, and leaves the rest of the day alone', (
    tester,
  ) async {
    await pump(tester, ShotSeed.typical());
    await tap(tester, find.text('+250 ml'));
    final log = stored(tester).logFor(ShotSeed.today)!;
    expect(log.waterMl, 250);
    expect(log.symptoms, ['Bloating']);
    await tap(tester, find.text('Undo'));
    expect(stored(tester).logFor(ShotSeed.today)!.waterMl, isNull);
    await close(tester);
  });

  testWidgets('the pill row marks today and takes it back', (tester) async {
    await pump(
      tester,
      homeSeed(cycleDay: 10, extra: const {'cc.bc.method': 'pill'}),
    );
    // A pack is not a cycle: no fertile words on the page.
    expect(find.textContaining('ertile'), findsNothing);
    bool? marked() =>
        container(tester).read(birthControlCheckInsProvider)[bcDateKey(
          ShotSeed.today,
        )];
    await tap(tester, find.text('Mark taken'));
    expect(marked(), isTrue);
    await tap(tester, find.text('Undo'));
    expect(marked(), isNull);
    await close(tester);
  });

  group('one Home for every goal', () {
    Map<String, Object> state(String name) =>
        homeStates().firstWhere((s) => s.$1 == name).$2;

    testWidgets('pregnancy leads with the week and offers no period', (
      tester,
    ) async {
      await pump(tester, state('pregnant'), height: 5200);
      expect(find.text('24 weeks + 3 days'), findsOneWidget);
      expect(find.text('When to get help'), findsWidgets);
      expect(key('home-period-started'), findsNothing);
      expect(key('quick-flow-medium'), findsNothing);
      expect(key('quick-Cramps'), findsOneWidget);
      await close(tester);
    });

    testWidgets('after a birth', (tester) async {
      await pump(tester, state('postpartum'), height: 5200);
      expect(find.text('2 weeks since the birth'), findsOneWidget);
      expect(find.textContaining('later than expected'), findsNothing);
      await close(tester);
    });

    testWidgets('after a loss nothing is counted and no baby is mentioned', (
      tester,
    ) async {
      await pump(tester, state('after-loss'));
      expect(find.text('No estimates for now'), findsOneWidget);
      expect(find.textContaining('birth'), findsNothing);
      expect(find.textContaining('Cycle day'), findsNothing);
      await close(tester);
    });

    testWidgets('trying to conceive says the fertile days once', (
      tester,
    ) async {
      await pump(tester, state('conceive'), height: 5200);
      expect(find.text('Most fertile days in about'), findsOneWidget);
      expect(find.text('Estimated fertile days'), findsNothing);
      expect(find.text('When to test'), findsOneWidget);
      await close(tester);
    });

    testWidgets('perimenopause keeps its flush log under the same ring', (
      tester,
    ) async {
      await pump(tester, state('perimenopause'), height: 5200);
      expect(key('cycle-dial-centre'), findsOneWidget);
      expect(find.text('Hot flush?'), findsOneWidget);
      expect(find.textContaining('later than expected'), findsNothing);
      await close(tester);
    });
  });

  testWidgets('every state fits 320 points at 200% text', (tester) async {
    for (final (name, prefs) in homeStates()) {
      await pump(tester, prefs, width: 320, height: 9000, textScale: 2);
      expect(tester.takeException(), isNull, reason: name);
      await close(tester);
    }
  });

  testWidgets('the status bar is covered as the page scrolls under it', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 12), height: 844);
    double amount() =>
        (tester.widget<CustomPaint>(key('status-bar-scrim').first).painter!
                as StatusBarScrimPainter)
            .amount
            .value;
    expect(amount(), 0);
    final position = tester
        .state<ScrollableState>(
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axis == Axis.vertical,
              )
              .first,
        )
        .position;
    position.jumpTo(12);
    await tester.pump();
    expect(amount(), closeTo(0.5, 0.01));
    position.jumpTo(400);
    await tester.pump();
    expect(amount(), 1);
    position.jumpTo(0);
    await tester.pump();
    expect(amount(), 0);
    await close(tester);
  });

  testWidgets('a week cell opens that day, and a future day cannot be logged', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 12), height: 1200);
    final tomorrow = addCalendarDays(ShotSeed.today, 1);
    await tap(tester, find.text('${tomorrow.day}').first);
    expect(find.text('You can log this day once it comes.'), findsOneWidget);
    expect(key('day-period-switch'), findsNothing);
    expect(key('day-log'), findsNothing);
    await close(tester);
  });
}
