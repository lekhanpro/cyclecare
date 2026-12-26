import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/tracking/presentation/home_cycle_dial.dart';
import 'package:cyclecare/widgets/item_pill.dart';
import 'package:cyclecare/widgets/page_header.dart';
import 'package:cyclecare/widgets/week_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;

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

  testWidgets('the first screen holds the answer, the actions and the cards', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 23), height: 844);
    double top(Finder f) => tester.getTopLeft(f.first).dy;
    final order = [
      key('home-date'),
      find.byType(WeekStrip),
      key('cycle-dial-centre'),
      key('home-period-started'),
      key('story-rail'),
    ].map(top).toList();
    for (var i = 1; i < order.length; i++) {
      expect(order[i], greaterThan(order[i - 1]));
    }
    // The titles of the cards clear the tab bar without scrolling.
    expect(top(key('story-rail')) + 60, lessThan(844 - 90));
    for (final name in ['home-symptoms', 'home-mood', 'home-water']) {
      expect(top(key(name)), closeTo(top(key('home-period-started')), 1));
    }
    // The rest is not built until it is scrolled to.
    expect(key('home-my-cycles'), findsNothing);
    expect(key('home-this-cycle'), findsNothing);
    await close(tester);
  });

  testWidgets('a period starts, counts and ends in one tap each, with undo', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 30));
    final before = stored(tester).periods.length;
    await tap(tester, key('home-period-started'));
    expect(stored(tester).periods, hasLength(before + 1));
    expect(tester.widget<Text>(key('home-sentence')).data, 'Day 1');

    await tap(tester, find.text('Undo'));
    expect(stored(tester).periods, hasLength(before));
    expect(tester.widget<Text>(key('home-sentence')).data, isNot('Day 1'));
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
    // A period is due, so its flow is offered.
    await pump(tester, ShotSeed.typical(cycleDay: 29));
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

  testWidgets('flow is offered while a period may come, and once', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 15));
    expect(key('quick-flow-medium'), findsNothing);
    expect(find.text('Flow'), findsNothing);
    expect(key('home-period-started'), findsOneWidget);
    await close(tester);
    await pump(tester, homeSeed(cycleDay: 3));
    expect(key('quick-flow-medium'), findsOneWidget);
    expect(find.text('Flow'), findsOneWidget);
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

  testWidgets('every phase and window is in sight, starting at the one now', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 23), height: 3900);
    expect(key('phase-bar-track'), findsOneWidget);
    expect(tester.getTopLeft(key('home-window-Luteal')).dx, closeTo(20, 1));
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
    }, height: 3900);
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
    // Nothing to say about water until there is some.
    expect(key('home-water-card'), findsNothing);
    await tap(tester, key('home-water'));
    expect(key('home-water-card'), findsOneWidget);
    expect(find.text('+250 ml'), findsOneWidget);
    final log = stored(tester).logFor(ShotSeed.today)!;
    expect(log.waterMl, 250);
    expect(log.symptoms, ['Bloating']);
    await tap(tester, find.text('Undo'));
    expect(stored(tester).logFor(ShotSeed.today)!.waterMl, isNull);
    await close(tester);
  });

  testWidgets('the pill button marks today and takes it back', (tester) async {
    await pump(
      tester,
      homeSeed(cycleDay: 10, extra: const {'cc.bc.method': 'pill'}),
    );
    // A pack is not a cycle: no fertile words on the page.
    expect(find.textContaining('ertile'), findsNothing);
    bool? marked() => container(
      tester,
    ).read(birthControlCheckInsProvider)[bcDateKey(ShotSeed.today)];
    await tap(tester, key('home-pill'));
    expect(find.text('Pill taken'), findsOneWidget);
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

  testWidgets('a day on the strip becomes the day of the page', (tester) async {
    await pump(tester, homeSeed(cycleDay: 12), height: 1600);
    Finder cell(DateTime day) =>
        key('strip-${DateFormat('yyyy-MM-dd').format(day)}');
    final past = addCalendarDays(ShotSeed.today, -2);
    await tap(tester, cell(past));
    expect(find.text('Day 10'), findsOneWidget);
    expect(find.text(DateFormat('EEE, MMM d').format(past)), findsOneWidget);
    expect(
      find.text('Log for ${DateFormat.MMMEd().format(past)}'),
      findsOneWidget,
    );
    await tap(tester, key('quick-Cramps'));
    expect(stored(tester).logFor(past)!.symptoms, ['Cramps']);
    expect(stored(tester).logFor(ShotSeed.today), isNull);

    await tap(tester, key('cycle-dial-today'));
    expect(find.text('Today’s log'), findsOneWidget);

    final tomorrow = addCalendarDays(ShotSeed.today, 1);
    await tap(tester, cell(tomorrow));
    expect(find.text('Day 13'), findsOneWidget);
    expect(find.textContaining('stimated fertile'), findsOneWidget);
    expect(find.text('You can log this day once it comes.'), findsOneWidget);
    expect(key('quick-Cramps'), findsNothing);
    await tester.tap(key('home-symptoms'), warnIfMissed: false);
    await settleShot(tester);
    expect(find.text('Day 13'), findsOneWidget, reason: 'nothing opened');
    await close(tester);
  });

  testWidgets('a past day can be made a period day, and a period day edited', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 23), height: 1600);
    final past = addCalendarDays(ShotSeed.today, -3);
    tester.widget<WeekStrip>(find.byType(WeekStrip)).onSelected(past);
    await settleShot(tester);
    await tap(tester, key('home-period-day'));
    expect(stored(tester).periodFor(past), isNotNull);
    await tap(tester, find.text('Undo'));
    expect(stored(tester).periodFor(past), isNull);
    final bled = addCalendarDays(ShotSeed.today, -21);
    tester.widget<WeekStrip>(find.byType(WeekStrip)).onSelected(bled);
    await settleShot(tester);
    expect(key('home-period-edit'), findsOneWidget);
    await close(tester);
  });

  testWidgets('everything logged shows as a picture, private things only as '
      'a lock when hidden', (tester) async {
    final log = DailyLog(
      date: ShotSeed.today,
      moods: const ['Calm'],
      symptoms: const ['Nausea'],
      sleepHours: 7,
      libido: 'High',
    );
    await pump(tester, homeSeed(cycleDay: 12, logs: [log]), height: 1600);
    expect(key('logged-Nausea'), findsOneWidget);
    // Offered already, so it is ticked there and not said twice.
    expect(tester.widget<ItemDisc>(key('quick-Calm')).selected, isTrue);
    expect(key('logged-Calm'), findsNothing);
    expect(key('logged-Sleep 7 h'), findsOneWidget);
    expect(find.textContaining('high'), findsOneWidget);
    await close(tester);

    await pump(
      tester,
      homeSeed(
        cycleDay: 12,
        logs: [log],
        extra: const {'cc.log.hide_private.v1': true},
      ),
      height: 1600,
    );
    expect(find.textContaining('high'), findsNothing);
    expect(key('logged-Private'), findsOneWidget);
    await close(tester);
  });

  testWidgets('what usually comes next carries its count, or says nothing', (
    tester,
  ) async {
    final seed = homeSeed(cycleDay: 20);
    final starts = <DateTime>[];
    var start = addCalendarDays(ShotSeed.today, -19);
    for (final length in const [28, 29, 28]) {
      start = addCalendarDays(start, -length);
      starts.add(start);
    }
    List<DailyLog> logs(int cycles) => [
      for (final start in starts.take(cycles))
        DailyLog(
          date: addCalendarDays(start, 21),
          symptoms: const ['Headache'],
        ),
    ];
    await pump(tester, seed, height: 3900);
    expect(key('home-next'), findsNothing);
    await close(tester);
    await pump(tester, homeSeed(cycleDay: 20, logs: logs(2)), height: 3900);
    expect(key('home-next'), findsNothing);
    await close(tester);
    await pump(tester, homeSeed(cycleDay: 20, logs: logs(3)), height: 3900);
    expect(
      find.text('Usually in about 2 days, in 3 of 3 cycles'),
      findsOneWidget,
    );
    // Said once: not on a card as well.
    expect(find.text('What usually comes next'), findsOneWidget);
    await close(tester);
  });

  testWidgets('my cycles: averages, or a way to have them', (tester) async {
    await pump(
      tester,
      homeSeed(cycleDay: 9, lengths: const [28]),
      height: 3900,
    );
    expect(key('home-add-past'), findsOneWidget);
    expect(find.text('Average cycle'), findsNothing);
    await close(tester);
    await pump(tester, homeSeed(cycleDay: 23), height: 3900);
    expect(find.text('Average cycle'), findsOneWidget);
    expect(find.text('In the usual range, 24 to 38 days'), findsOneWidget);
    await close(tester);
    // On hormones a bleed is not a cycle to compare.
    await pump(
      tester,
      homeSeed(cycleDay: 23, extra: const {'cc.bc.method': 'pill'}),
      height: 3900,
    );
    expect(find.textContaining('usual range'), findsNothing);
    await close(tester);
  });

  testWidgets('after a loss: no cycles, no fertility, no babies anywhere', (
    tester,
  ) async {
    await pump(
      tester,
      homeStates().firstWhere((s) => s.$1 == 'after-loss').$2,
      height: 4200,
    );
    expect(key('home-my-cycles'), findsNothing);
    expect(key('home-this-cycle'), findsNothing);
    expect(key('tool-pregnancy'), findsNothing);
    expect(key('tool-contraception'), findsNothing);
    expect(find.text('Rest'), findsOneWidget);
    final said = RegExp(
      'baby|birth|fertil|ovulat|pregnan',
      caseSensitive: false,
    );
    expect(find.textContaining(said), findsNothing);
    await close(tester);
  });

  testWidgets('a saved start draws a tick, then shows the new estimate', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 30), reducedMotion: false);
    double tick() =>
        (tester.widget<CustomPaint>(key('cycle-dial-paint')).painter!
                as CycleDialPainter)
            .tick
            .value;
    expect(tick(), 1);
    await tester.tap(key('home-period-started'));
    for (var i = 0; i < 6 && tick() == 1; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tick(), lessThan(1));
    await tester.pump(const Duration(milliseconds: 950));
    expect(tick(), 1);
    expect(tester.widget<Text>(key('home-sentence')).data, 'Day 1');
    await close(tester);
  });

  testWidgets('with reduced motion the new estimate is there at once', (
    tester,
  ) async {
    await pump(tester, homeSeed(cycleDay: 30));
    await tap(tester, key('home-period-started'));
    final painter =
        tester.widget<CustomPaint>(key('cycle-dial-paint')).painter!
            as CycleDialPainter;
    expect(painter.tick.value, 1);
    await close(tester);
  });

  testWidgets('partner is one tap from the top', (tester) async {
    await pump(tester, homeSeed(cycleDay: 12), height: 844);
    expect(find.bySemanticsLabel('Partner'), findsWidgets);
    await tap(tester, key('home-partner'));
    expect(find.byType(PartnerHubScreen), findsOneWidget);
    await close(tester);
  });
}
