import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/modes/application/conceive_controller.dart';
import 'package:cyclecare/features/modes/application/hot_flush_controller.dart';
import 'package:cyclecare/features/modes/domain/conceive_guidance.dart';
import 'package:cyclecare/features/modes/domain/perimenopause_guidance.dart';
import 'package:cyclecare/features/modes/mode_screens.dart';
import 'package:cyclecare/features/pregnancy/application/pregnancy_lists_controller.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pregnancy/fakes.dart';

void main() {
  // The prediction engine reads the real clock, so these follow it.
  final today = calendarDay(DateTime.now());
  late TestWorld world;
  setUp(() => world = TestWorld(today.add(const Duration(hours: 10))));

  List<CycleEvent> cycles(int cycleDay, [List<int>? lengths]) {
    var start = addCalendarDays(today, 1 - cycleDay);
    final out = [period(start)];
    for (final length in lengths ?? [28, 28, 28, 28]) {
      start = addCalendarDays(start, -length);
      out.add(period(start));
    }
    return out;
  }

  group('conceive guidance', () {
    test('a positive test counts only in this cycle', () {
      DateTime? positive(List<DailyLog> logs) =>
          positiveTestDay(periods: cycles(33), logs: logs, today: today);
      DailyLog test(int ago, String result) =>
          DailyLog(date: addCalendarDays(today, -ago), pregnancyTest: result);
      expect(positive([test(1, 'Positive')]), addCalendarDays(today, -1));
      expect(positive([test(40, 'Positive')]), isNull);
      expect(positive([test(1, 'Negative'), test(2, 'Unclear')]), isNull);
    });

    test('help is suggested by age and time', () {
      SeekHelpAdvice at(int? birthYear, DateTime? since) => seekHelpAdvice(
        birthYear: birthYear,
        tryingSince: since,
        today: DateTime(2026, 12, 26),
      );
      expect(at(1998, DateTime(2026, 5, 1)).isTime, isFalse);
      expect(at(1998, DateTime(2025, 12, 26)).isTime, isTrue);
      expect(at(1988, DateTime(2026, 6, 26)).isTime, isTrue);
      expect(at(1988, DateTime(2026, 6, 27)).isTime, isFalse);
      expect(at(1988, null).lines.first, contains('6 months'));
      expect(at(null, null).lines.first, contains('35 or over'));
    });

    test('with no estimate, the 21-day rule is all there is to say', () {
      expect(
        pregnancyTestAdvice(prediction: null, logs: const [], today: today),
        [contains('21 days')],
      );
    });
  });

  group('perimenopause guidance', () {
    test('months count by the calendar', () {
      expect(
        wholeMonthsBetween(DateTime(2025, 12, 26), DateTime(2026, 12, 26)),
        12,
      );
      expect(
        wholeMonthsBetween(DateTime(2025, 12, 27), DateTime(2026, 12, 26)),
        11,
      );
      expect(
        wholeMonthsBetween(DateTime(2026, 1, 31), DateTime(2026, 2, 28)),
        1,
      );
    });

    test('bleeding after twelve months is found, including spotting', () {
      DateTime? late(List<DateTime> days) =>
          bleedingAfterTwelveMonths(days, DateTime(2026, 12, 26));
      expect(
        late([DateTime(2025, 5, 1), DateTime(2026, 12, 1)]),
        DateTime(2026, 12, 1),
      );
      expect(late([DateTime(2026, 1, 1), DateTime(2026, 12, 1)]), isNull);
      expect(
        late([DateTime(2025), DateTime(2026, 11, 1), DateTime(2026, 11, 2)]),
        DateTime(2026, 11, 1),
      );
      final days = bleedingDays(
        periods: const [],
        logs: [
          DailyLog(date: today, flow: FlowIntensity.spotting),
          DailyLog(date: addCalendarDays(today, -1), flow: FlowIntensity.none),
        ],
        today: today,
      );
      expect(days, [today]);
    });

    test('months keep not logged apart from none', () {
      final months = changeMonths(
        periods: [
          period(DateTime(2026, 7, 1)),
          period(DateTime(2026, 9, 10)),
          period(DateTime(2026, 11, 1)),
          period(DateTime(2026, 11, 28)),
        ],
        logs: [
          DailyLog(date: DateTime(2026, 8, 3), symptoms: const ['Cramps']),
          DailyLog(
            date: DateTime(2026, 12, 1),
            symptoms: const ['Night sweats'],
            sleepHours: 5,
          ),
          DailyLog(date: DateTime(2026, 12, 2), sleepHours: 8),
          // Too long ago, and still to come.
          DailyLog(date: DateTime(2026, 6, 30), sleepHours: 1),
          DailyLog(date: DateTime(2026, 12, 30), sleepHours: 1),
        ],
        flushes: [
          DateTime(2025, 12, 5),
          DateTime(2026, 10, 1, 23, 30),
          DateTime(2026, 12, 26, 9),
          DateTime(2026, 12, 26, 11),
        ],
        today: DateTime(2026, 12, 26),
      );
      expect([for (final m in months) m.month.month], [7, 8, 9, 10, 11, 12]);
      expect(
        [for (final m in months) m.flushes],
        [null, null, null, 1, null, 2],
      );
      expect(
        [for (final m in months) m.sweatDays],
        [null, 0, null, null, null, 1],
      );
      expect(months.last.sleepHours, 6.5);
      expect(months.last.sleepNights, 2);
      expect(months.first.sleepHours, isNull);
      expect(
        [for (final m in months) m.daysBetweenBleeds],
        [null, null, 71, null, 52, null],
      );
    });

    test('changes are described, never staged', () {
      final varied = cycleChangeObservations(
        periods: cycles(5, [24, 35, 22, 65, 30]),
        today: today,
      );
      expect(varied.first, contains('differed by 7 days or more'));
      expect(varied.last, contains('60 days or longer'));
      final steady = cycleChangeObservations(periods: cycles(5), today: today);
      expect(steady.single, contains('between 28 and 28'));
      expect(
        [...varied, ...steady].join().toLowerCase(),
        isNot(contains('stage')),
      );
      expect(
        cycleChangeObservations(periods: cycles(5, [28]), today: today),
        isEmpty,
      );
    });
  });

  testWidgets('today, chart and tests while trying to conceive', (
    tester,
  ) async {
    final periods = cycles(12);
    seed(
      goal: TrackingGoal.tryingToConceive,
      periods: periods,
      birthYear: 1996,
      logs: [
        for (var i = 2; i < 12; i++)
          DailyLog(
            date: addCalendarDays(today, i - 11),
            temperatureCelsius: 36.4 + (i.isEven ? 0.05 : 0),
            temperatureContext: const ['Usual conditions'],
            cervicalMucus: i > 8 ? 'Egg-white' : 'Sticky',
            ovulationTest: i == 11 ? 'Positive' : 'Negative',
            intimacy: i == 9 ? 'Partnered' : null,
          ),
      ],
    );
    final container = world.container();
    await pumpScreen(
      tester,
      container,
      const ModeDashboardScreen(),
      size: const Size(390, 3000),
    );
    expect(find.text('Estimated fertile days'), findsOneWidget);
    expect(find.text('Today is one of them.'), findsOneWidget);
    // The checklist is on the page, not behind anything.
    for (final item in preconceptionChecklist) {
      expect(find.text(item.text), findsOneWidget);
    }
    await tapOn(tester, find.text('Check if cervical screening is due'));
    expect(
      container.read(pregnancyListsProvider).requireValue.done,
      contains('pre.screening'),
    );
    await tapOn(tester, find.text('Why these days?'));
    expect(find.textContaining('not a way to avoid pregnancy'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Close why these days?'));
    await tapOn(tester, find.text('List'));
    expect(find.textContaining('LH positive'), findsOneWidget);
    expect(find.textContaining('sex'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a positive test leads gently to pregnancy dates', (
    tester,
  ) async {
    final periods = cycles(33);
    seed(
      goal: TrackingGoal.tryingToConceive,
      periods: periods,
      logs: [
        DailyLog(date: addCalendarDays(today, -1), pregnancyTest: 'Positive'),
      ],
    );
    final container = world.container();
    await pumpScreen(tester, container, const ModeDashboardScreen());
    expect(find.text('You logged a positive test'), findsOneWidget);
    expect(
      find.textContaining(RegExp('congrat', caseSensitive: false)),
      findsNothing,
    );
    await tapOn(tester, find.byKey(const ValueKey('start-pregnancy')));
    expect(find.text('4 weeks + 4 days'), findsOneWidget);
    await tapOn(tester, find.text('Save dates'));
    final state = container.read(pregnancyProvider).requireValue;
    expect(state.isActive, isTrue);
    expect(state.dating, PregnancyDating.lastPeriod);
    expect(
      container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .preferences
          .goal,
      TrackingGoal.pregnancy,
    );
    expect(find.text('Your pregnancy space'), findsOneWidget);
  });

  testWidgets('not this month can hide fertility for a week', (tester) async {
    seed(goal: TrackingGoal.tryingToConceive, periods: cycles(2));
    final container = world.container();
    await pumpScreen(tester, container, const ModeDashboardScreen());
    expect(find.text('Not this month'), findsOneWidget);
    await tapOn(tester, find.text('Hide fertility details for a week'));
    expect(find.text('Estimated fertile days'), findsNothing);
    expect(
      container.read(conceiveChoicesProvider).requireValue.quietUntil,
      addCalendarDays(today, 6),
    );
    await tapOn(tester, find.text('Show them now'));
    expect(find.text('Estimated fertile days'), findsOneWidget);
  });

  testWidgets('a hot flush is one tap, with undo', (tester) async {
    seed(goal: TrackingGoal.perimenopause, periods: cycles(40));
    final container = world.container();
    await pumpScreen(tester, container, const ModeDashboardScreen());
    await tapOn(tester, find.byKey(const ValueKey('flush-strong')));
    expect(
      container.read(hotFlushesProvider).requireValue.single.severity,
      FlushSeverity.strong,
    );
    expect(find.text('Today: 1. Last 14 days: 1, 1 strong.'), findsOneWidget);
    await tapOn(tester, find.text('Undo'));
    expect(container.read(hotFlushesProvider).requireValue, isEmpty);
  });

  testWidgets('months are compared in counts, without a score', (tester) async {
    final today = DateTime(2026, 12, 26);
    seed(
      goal: TrackingGoal.perimenopause,
      periods: [
        period(addCalendarDays(today, -20)),
        period(addCalendarDays(today, -61)),
      ],
      logs: [
        for (var i = 0; i < 4; i++)
          DailyLog(
            date: addCalendarDays(today, -i),
            sleepHours: 6,
            symptoms: i == 0 ? const ['Night sweats'] : const ['Headache'],
          ),
      ],
    );
    await pumpScreen(
      tester,
      TestWorld(DateTime(2026, 12, 26, 10)).container(),
      const ModeDashboardScreen(),
      size: const Size(390, 3000),
    );
    expect(find.text('Hot flushes'), findsNothing, reason: 'none recorded');
    expect(find.text('Nights with sweats'), findsOneWidget);
    expect(
      find.textContaining('So far this month: 6.0.\nFrom 4 nights'),
      findsOneWidget,
    );
    expect(find.textContaining('So far this month: 41.'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('November not logged, December 1')),
      findsOneWidget,
    );
    expect(
      find.textContaining(RegExp('score|stage', caseSensitive: false)),
      findsNothing,
    );
  });

  testWidgets('bleeding after a year without asks for a doctor', (
    tester,
  ) async {
    seed(
      goal: TrackingGoal.perimenopause,
      periods: [period(addCalendarDays(today, -640))],
      logs: [DailyLog(date: today, flow: FlowIntensity.spotting)],
    );
    await pumpScreen(tester, world.container(), const ModeDashboardScreen());
    expect(find.text('See a doctor about this bleeding'), findsOneWidget);
  });

  testWidgets('another goal is not offered over a running pregnancy', (
    tester,
  ) async {
    seed(
      goal: TrackingGoal.pregnancy,
      extra: {
        'cc.preg.active': true,
        'cc.preg.dueDate': addCalendarDays(today, 100).toIso8601String(),
      },
    );
    final container = world.container();
    await container.read(cycleTrackerControllerProvider.future);
    await pumpScreen(
      tester,
      container,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () =>
                showModeChange(context, ref, TrackingGoal.trackPeriods),
            child: const Text('Switch'),
          ),
        ),
      ),
    );
    await tapOn(tester, find.text('Switch'));
    expect(find.text('Stop pregnancy tracking'), findsOneWidget);
    await tapOn(tester, find.byKey(const ValueKey('ending-ended')));
    await tapOn(tester, find.text('Continue'));
    expect(find.text('Page /pregnancy'), findsOneWidget);
    expect(container.read(pregnancyProvider).requireValue.isActive, isFalse);
  });

  for (final goal in TrackingGoal.values) {
    testWidgets('${goal.name} dashboard fits 320 px at 200% text', (
      tester,
    ) async {
      seed(
        goal: goal,
        periods: cycles(12, [24, 35, 22, 65]),
        birthYear: 1983,
        logs: [
          DailyLog(
            date: today,
            temperatureCelsius: 36.5,
            cervicalMucus: 'Creamy',
            sleepHours: 6,
            symptoms: const ['Night sweats'],
          ),
        ],
      );
      await pumpScreen(
        tester,
        world.container(),
        const ModeDashboardScreen(),
        scale: 2,
        size: const Size(320, 900),
      );
      await scrollThrough(tester);
    });
  }
}
