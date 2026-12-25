import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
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
}
