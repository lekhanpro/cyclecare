import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/insights_summary.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_tone_chip.dart';
import 'package:cyclecare/features/tracking/presentation/insights_all_cycles.dart';
import 'package:cyclecare/features/tracking/presentation/insights_cycles.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:cyclecare/features/tracking/presentation/temperature_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Five cycles of history with daily logs, enough for every section to show.
class _SeededController extends CycleTrackerController {
  @override
  Future<CycleTrackerState> build() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastStart = today.subtract(const Duration(days: 3));
    const lengths = [28, 30, 27, 29, 28];
    final starts = <DateTime>[lastStart];
    for (final l in lengths) {
      starts.add(starts.last.subtract(Duration(days: l)));
    }
    final periods = [
      for (var i = 0; i < starts.length; i++)
        CycleEvent(
          id: 'p$i',
          startDate: starts[i],
          endDate: starts[i].add(const Duration(days: 4)),
        ),
    ];
    const moods = ['Calm', 'Tired', 'Happy', 'Irritable'];
    final logs = [
      for (var d = 0; d < 150; d++)
        if (d % 3 != 0)
          DailyLog(
            date: today.subtract(Duration(days: d)),
            mood: moods[d % moods.length],
            symptoms: d % 28 < 3 ? const ['Cramps'] : const ['Bloating'],
            painLevel: d % 28 < 3 ? 5 : 1,
            sleepHours: 6.5 + (d % 4) * 0.5,
            waterMl: 1200 + (d % 3) * 400,
          ),
    ];
    const prefs = CyclePreferences(onboardingCompleted: true);
    return CycleTrackerState(
      periods: periods,
      logs: logs,
      preferences: prefs,
      prediction: const CyclePredictionService().buildPrediction(
        periods: periods,
        preferences: prefs,
      ),
      selectedDate: today,
    );
  }
}

Widget _app() => ProviderScope(
  overrides: [
    cycleTrackerControllerProvider.overrideWith(_SeededController.new),
  ],
  child: MaterialApp(
    theme: AppTheme.light(AppPalette.pinkRose.seed),
    home: const InsightsScreen(),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  // The app opens a tab only after settings load; here the screen is first.
  await tester.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  void size(WidgetTester tester, Size s) {
    tester.view.physicalSize = s;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('the numbers on the page are the ones recorded', (tester) async {
    size(tester, const Size(430, 12000));
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(find.text('5 finished cycles recorded.'), findsOneWidget);
    expect(
      find.text('27 to 30 days, so they vary by up to 3 days.'),
      findsOneWidget,
    );
    expect(
      find.textContaining(RegExp(r'^The last \d estimates were off by')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cycle opens its details and can be left out', (tester) async {
    size(tester, const Size(430, 3000));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const InsightsScreen(),
        ),
      ),
    );
    await _settle(tester);
    // Nothing recorded: the page offers both ways to begin.
    expect(find.text('Add past periods'), findsOneWidget);
    expect(find.text('Import from a file'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(InsightsScreen)),
    );
    final tracker = container.read(cycleTrackerControllerProvider.notifier);
    final today = calendarDay(DateTime.now());
    for (final ago in [90, 61, 33, 5]) {
      await tracker.upsertPeriod(
        startDate: addCalendarDays(today, -ago),
        endDate: addCalendarDays(today, 4 - ago),
      );
    }
    await _settle(tester);
    await _settle(tester);
    expect(find.text('3 finished cycles recorded.'), findsOneWidget);
    expect(find.text('How regular they are'), findsOneWidget);

    await tester.tap(find.text('29 days').first);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('insights-exclude')));
    await _settle(tester);
    final periods = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .periods;
    expect(
      periods.where((p) => p.excludeFromPredictions).single.startDate,
      addCalendarDays(today, -90),
    );
    await _settle(tester);
    // Two counted cycles are too few to call regular.
    expect(find.text('How regular they are'), findsNothing);
    expect(find.textContaining('Left out'), findsOneWidget);
  });

  testWidgets('estimates turned off take their numbers with them', (
    tester,
  ) async {
    size(tester, const Size(430, 12000));
    SharedPreferences.setMockInitialValues({'cc.predict_periods': false});
    await tester.pumpWidget(_app());
    await _settle(tester);
    await _settle(tester);
    expect(find.text('How close estimates came'), findsNothing);
    expect(find.text('Next period, estimated'), findsNothing);
    expect(find.text('Fertile days, estimated'), findsNothing);
    expect(find.text('Ovulation, estimated'), findsNothing);
    expect(find.text('You turned period predictions off.'), findsOneWidget);
    expect(find.text('Your cycles'), findsOneWidget);
  });

  testWidgets('nothing overflows at 320 points and 200% text', (tester) async {
    size(tester, const Size(320, 16000));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(find.text('Your cycles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the usual numbers and both reports are near the top', (
    tester,
  ) async {
    size(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(find.bySemanticsLabel('Average cycle, 28 days'), findsOneWidget);
    expect(find.bySemanticsLabel('Average period, 5 days'), findsOneWidget);
    // The words Today uses. Five cycles are too few for the pattern check to
    // call their spread usual (review 3.1, finding 11).
    expect(find.text('Not enough cycles yet to say more'), findsOneWidget);
    expect(find.text('In the usual range, up to 8 days'), findsOneWidget);
    expect(
      find.text('Report for an appointment').hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Your year in review').hitTestable(), findsOneWidget);
  });

  testWidgets('a name on top jumps to its part, and marks where you are', (
    tester,
  ) async {
    size(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await _settle(tester);
    // Far parts are not built until they are asked for.
    expect(find.text('Across your cycle'), findsNothing);
    bool marked(String name) => tester
        .widget<ToneChip>(find.byKey(ValueKey('insights-part-$name')))
        .selected;

    Future<void> jump(String name) async {
      final chip = find.byKey(ValueKey('insights-part-$name'));
      await tester.ensureVisible(chip);
      await tester.pump();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    await jump('Pain');
    expect(find.text('Pain').hitTestable(), findsWidgets);
    expect(find.text('What helped'), findsOneWidget);
    expect(marked('Pain'), isTrue);
    await jump('Cycles');
    expect(
      find.text('5 finished cycles recorded.').hitTestable(),
      findsOneWidget,
    );
    expect(marked('Cycles'), isTrue);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(marked('Cycles'), isFalse, reason: 'it follows the page');
  });

  testWidgets('one symptom at a time under the bars', (tester) async {
    size(tester, const Size(390, 12000));
    await tester.pumpWidget(_app());
    await _settle(tester);
    String said() => tester
        .getSemantics(find.byKey(const ValueKey('insights-cycle-p1')))
        .value;
    expect(said(), contains('estimated fertile days'));
    expect(said(), contains('estimated ovulation day'));
    expect(said(), contains('Bloating on days'));
    final cramps = find.byKey(const ValueKey('insights-lane-Cramps'));
    await tester.ensureVisible(cramps);
    await tester.pump();
    await tester.tap(cramps);
    await _settle(tester);
    expect(said(), contains('Cramps'));
    expect(said(), isNot(contains('Bloating')));
    await tester.drag(cramps, const Offset(400, 0));
    await _settle(tester);
    await tester.tap(find.text('None').first);
    await _settle(tester);
    expect(said(), isNot(contains('Cramps')));
  });

  testWidgets('all cycles: ten years, lazily, narrowed to the last few', (
    tester,
  ) async {
    size(tester, const Size(390, 844));
    final today = calendarDay(DateTime.now());
    final periods = [
      for (var i = 0; i < 130; i++)
        CycleEvent(
          id: 'p$i',
          startDate: addCalendarDays(today, -10 - 28 * i),
          endDate: addCalendarDays(today, -6 - 28 * i),
        ),
    ];
    SharedPreferences.setMockInitialValues({});
    final repository = CycleRepository(await SharedPreferences.getInstance());
    await repository.savePeriods(periods);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cycleRepositoryProvider.overrideWith((ref) async => repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const AllCyclesPage(),
        ),
      ),
    );
    await _settle(tester);
    await _settle(tester);
    expect(find.byType(CycleRow).evaluate().length, inInclusiveRange(5, 20));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('insights-cycle-p129')),
      4000,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
          .first,
    );
    expect(find.byKey(const ValueKey('insights-cycle-p129')), findsOneWidget);
    await tester.drag(
      find.byType(ListView).first,
      const Offset(0, 40000),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('3'));
    await _settle(tester);
    // The one still going, and the last three that are over.
    expect(find.byType(CycleRow), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden private sections leave only bleeding under the chart', (
    tester,
  ) async {
    List<String> names({required bool showPrivate}) => [
      for (final lane in TemperatureLane.of(const [
        LaneDay(day: 1, flow: FlowIntensity.medium),
        LaneDay(
          day: 13,
          ovulationTest: 'Positive',
          mucus: 'Creamy',
          intimacy: true,
        ),
      ], showPrivate: showPrivate))
        lane.name,
    ];
    expect(names(showPrivate: true), ['Test', 'Mucus', 'Intimacy', 'Flow']);
    expect(names(showPrivate: false), ['Flow']);
  });
}
