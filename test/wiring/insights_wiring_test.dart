import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/patterns/application/patterns_provider.dart';
import 'package:cyclecare/features/patterns/domain/pattern_finder.dart';
import 'package:cyclecare/features/patterns/patterns.dart';
import 'package:cyclecare/features/patterns/presentation/compare_cycles_screen.dart';
import 'package:cyclecare/features/patterns/presentation/patterns_screen.dart';
import 'package:cyclecare/features/patterns/presentation/your_year_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/presentation/cycle_review_screen.dart';
import 'package:cyclecare/features/tracking/presentation/insights_all_cycles.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../journeys/ten_years_journey_test.dart' show tenYears;
import '../shots/patterns_shots_test.dart' show patternsSeed, syncPatterns;
import '../shots/shot_harness.dart';
import '../support/home_seeds.dart' show homeSeed;

final _patterns = find.byType(PatternsCard);
final _compare = find.byType(CompareCyclesCard);
final _year = find.byType(YourYearCard);

/// Tall enough that the whole page is built.
const _whole = 16000.0;

Map<String, Object> _ended({required bool birth}) => {
  ...patternsSeed(),
  'cc.life.postpartum_since': ShotSeed.today.toIso8601String(),
  'cc.life.postpartum_birth': birth,
};

List<DailyLog> _logs(int days) => [
  for (var ago = 0; ago < days; ago++)
    DailyLog(
      date: addCalendarDays(ShotSeed.today, -ago),
      symptoms: const ['Headache'],
    ),
];

/// Logged days and no period at all.
Map<String, Object> _daysOnly(int days) => ShotSeed.encode(
  periods: const [],
  logs: _logs(days),
  preferences: const CyclePreferences(onboardingCompleted: true),
);

void main() {
  Future<void> open(
    WidgetTester tester,
    Map<String, Object> prefs, {
    String route = '/insights',
    double height = _whole,
    double width = 390,
    double textScale = 1,
    List<Override>? overrides,
  }) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: route,
      prefs: prefs,
      overrides: overrides ?? syncPatterns,
      height: height,
      width: width,
      textScale: textScale,
    );
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pump();
    await tester.tap(target);
    await settleShot(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settleShot(tester);
  }

  testWidgets('Insights opens all three pages and comes back to the same place', (
    tester,
  ) async {
    await open(tester, patternsSeed());
    for (final (card, page) in [
      (_compare, CompareCyclesScreen),
      (_patterns, PatternsScreen),
      (_year, YourYearScreen),
    ]) {
      final top = tester.getTopLeft(card).dy;
      await tap(tester, card);
      expect(find.byType(page), findsOneWidget);
      await back(tester);
      expect(find.byType(page), findsNothing);
      expect(card, findsOneWidget);
      expect(tester.getTopLeft(card).dy, top);
    }
    await close(tester);
  });

  testWidgets('each sits with what it is about', (tester) async {
    await open(tester, patternsSeed());
    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(y(_compare), greaterThan(y(find.text('Your cycles'))));
    expect(y(_compare), lessThan(y(find.text('How regular they are'))));
    expect(y(_patterns), greaterThan(y(find.text('Symptoms by cycle day'))));
    expect(y(_patterns), greaterThan(y(find.text('Across your cycle'))));
    expect(y(_year), greaterThan(y(_patterns)));
    await close(tester);
  });

  for (final (stage, prefs) in [
    ('pregnancy', () => {...patternsSeed(), 'cc.preg.active': true}),
    ('the time after a birth', () => _ended(birth: true)),
    ('the time after a loss', () => _ended(birth: false)),
  ]) {
    testWidgets('$stage never offers to compare cycles', (tester) async {
      await open(tester, prefs());
      expect(_compare, findsNothing);
      expect(find.text('Compare cycles'), findsNothing);
      // What was logged is still theirs, with nothing cyclic in it.
      expect(_patterns, findsOneWidget);
      expect(_year, findsOneWidget);
      expect(
        find.descendant(
          of: _patterns,
          matching: find.textContaining(RegExp('period|cycle')),
        ),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, prefs(), route: '/cycle-review', height: 4000);
      expect(find.byType(CycleReviewScreen), findsOneWidget);
      expect(find.text('Compare cycles'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpShotScreen(tester, const AllCyclesPage(), prefs: prefs());
      expect(find.text('All cycles'), findsOneWidget);
      expect(find.text('Compare cycles'), findsNothing);
      await close(tester);
    });
  }

  testWidgets('first period mode, trying to conceive and perimenopause keep '
      'all three', (tester) async {
    for (final (stage, prefs) in [
      (
        isA<EstimatePolicy>().having((p) => p.firstPeriods, 'mode', isTrue),
        {...patternsSeed(), 'cc.stages.first_period.v1': '{"on":true}'},
      ),
      (
        isA<EstimatePolicy>().having(
          (p) => p.stage,
          'stage',
          LifeStage.tryingToConceive,
        ),
        homeSeed(
          cycleDay: 9,
          goal: TrackingGoal.tryingToConceive,
          logs: _logs(80),
        ),
      ),
      (
        isA<EstimatePolicy>().having(
          (p) => p.stage,
          'stage',
          LifeStage.perimenopause,
        ),
        homeSeed(
          cycleDay: 52,
          goal: TrackingGoal.perimenopause,
          logs: _logs(80),
        ),
      ),
    ]) {
      await open(tester, prefs);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(CycleCareApp)),
        ).read(estimatePolicyProvider),
        stage,
      );
      expect(_compare, findsOneWidget);
      expect(_patterns, findsOneWidget);
      expect(_year, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    await close(tester);
  });

  testWidgets('a short history names what is missing, without empty rows', (
    tester,
  ) async {
    await open(
      tester,
      ShotSeed.encode(
        periods: [CycleEvent(id: 'one', startDate: ShotSeed.today)],
        logs: [DailyLog(date: ShotSeed.today, mood: 'Calm')],
        preferences: const CyclePreferences(onboardingCompleted: true),
      ),
    );
    expect(_patterns, findsNothing);
    expect(_compare, findsNothing);
    expect(_year, findsNothing);
    expect(find.text('Needs 60 logged days. You have 1.'), findsOneWidget);
    await close(tester);
  });

  testWidgets('sixty logged days bring the row and drop the note', (
    tester,
  ) async {
    await open(tester, _daysOnly(59));
    expect(find.text('Add past periods'), findsOneWidget);
    expect(_patterns, findsNothing);
    expect(_year, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, _daysOnly(60));
    expect(_patterns, findsOneWidget);
    expect(_compare, findsNothing);
    await tap(tester, _patterns);
    expect(find.byType(PatternsScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('Hide private reaches what the rows are worked out from', (
    tester,
  ) async {
    for (final hidden in [true, false]) {
      final asked = <PatternInput>[];
      await open(
        tester,
        {..._daysOnly(80), 'cc.log.hide_private.v1': hidden},
        overrides: [
          patternsRunnerProvider.overrideWithValue((input) async {
            asked.add(input);
            return findPatternsFor(input);
          }),
        ],
      );
      expect(_patterns, findsOneWidget);
      expect(asked.last.includePrivate, !hidden);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    await close(tester);
  });

  testWidgets('all cycles and the year in review lead to comparing them', (
    tester,
  ) async {
    await open(tester, patternsSeed());
    await tap(tester, find.byKey(const ValueKey('insights-all-cycles')));
    expect(find.byType(AllCyclesPage), findsOneWidget);
    await tap(tester, _compare);
    expect(find.byType(CompareCyclesScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(AllCyclesPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    await open(tester, patternsSeed(), route: '/cycle-review', height: 4000);
    await tap(tester, _compare);
    expect(find.byType(CompareCyclesScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('one recorded period gives nothing to compare', (tester) async {
    final one = ShotSeed.encode(
      periods: [CycleEvent(id: 'one', startDate: ShotSeed.today)],
      logs: const [],
      preferences: const CyclePreferences(onboardingCompleted: true),
    );
    await open(tester, one, route: '/cycle-review', height: 4000);
    expect(find.text('Periods started'), findsOneWidget);
    expect(_compare, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpShotScreen(tester, const AllCyclesPage(), prefs: one);
    expect(_compare, findsNothing);
    await close(tester);
  });

  testWidgets('ten years: nothing is worked out until its row is near, then '
      'once, and never behind another tab', (tester) async {
    var runs = 0;
    await open(
      tester,
      tenYears(),
      height: 844,
      overrides: [
        patternsRunnerProvider.overrideWithValue((input) async {
          runs++;
          return findPatternsFor(input);
        }),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    expect(find.byType(InsightsScreen), findsOneWidget);
    expect(runs, 0);
    expect(container.exists(compareSourceProvider), isFalse);
    expect(container.exists(yourYearProvider), isFalse);

    final list = find
        .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
        .first;
    await tester.scrollUntilVisible(_patterns, 300, scrollable: list);
    await settleShot(tester);
    expect(runs, 1);
    // Frames and scrolling do not ask again.
    await tester.drag(list, const Offset(0, -80));
    await settleShot(tester);
    expect(runs, 1);

    // Picking days in the calendar publishes a new state every time.
    final place = tester.state<ScrollableState>(list).position.pixels;
    container.read(appRouterProvider).go('/calendar');
    await settleShot(tester);
    for (var ago = 1; ago <= 3; ago++) {
      await container
          .read(cycleTrackerControllerProvider.notifier)
          .selectDate(ShotSeed.today.subtract(Duration(days: ago)));
      await settleShot(tester, frames: 2);
    }
    expect(runs, 1);
    container.read(appRouterProvider).go('/insights');
    await settleShot(tester);
    expect(tester.state<ScrollableState>(list).position.pixels, place);
    expect(_patterns, findsOneWidget);
    await close(tester);
  });

  testWidgets('the rows fit at 320 points and 200% text', (tester) async {
    await open(
      tester,
      patternsSeed(),
      width: 320,
      textScale: 2,
      height: 24000,
    );
    expect(_compare, findsOneWidget);
    expect(_patterns, findsOneWidget);
    expect(_year, findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('insights-all-cycles')));
    expect(_compare, findsOneWidget);
    await close(tester);
  });

  testShot('where the rows sit', (tester) async {
    await open(tester, patternsSeed(), height: 5600);
    await captureShot(tester, 'wiring-insights');
    await tap(tester, find.byKey(const ValueKey('insights-all-cycles')));
    await captureShot(tester, 'wiring-all-cycles');
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, patternsSeed(), route: '/cycle-review', height: 2600);
    await captureShot(tester, 'wiring-review');
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, _ended(birth: false), height: 3600);
    await captureShot(tester, 'wiring-insights-loss');
  });
}
