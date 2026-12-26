// "Say it in your own words": the same questions, dates and care as the log.

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _field = key('quick-words-field');

void main() {
  Map<String, Object> periods(List<int> starts, [Map<String, Object>? extra]) =>
      {
        ...ShotSeed.encode(
          periods: [
            for (final start in starts)
              CycleEvent(
                id: 'p$start',
                startDate: ago(start),
                endDate: ago(start - 4),
              ),
          ],
          logs: const [],
          preferences: const CyclePreferences(onboardingCompleted: true),
        ),
        ...?extra,
      };

  Future<ProviderContainer> say(
    WidgetTester tester,
    Map<String, Object> prefs,
    String words,
  ) async {
    final c = await openApp(
      tester,
      QuickWordsScreen.route,
      prefs,
      height: 2200,
    );
    await tester.enterText(_field, words);
    await settleShot(tester, frames: 4);
    await tapOn(tester, key('quick-words-save'));
    return c;
  }

  for (final (name, prefs) in [
    ('mid-cycle', () => periods([72, 44, 16])),
    ('after a loss', () => periods([90], ended(birth: false, days: 40))),
    ('after a birth', () => periods([330], ended(birth: true, days: 60))),
  ]) {
    testWidgets('$name bleeding asks whether it is a period', (tester) async {
      final c = await say(tester, prefs(), 'heavy flow');
      final before = records(c).periods.length;
      expect(find.text('Is this a period?'), findsOneWidget);
      await tapOn(tester, find.text('Yes, a period'));
      expect(records(c).periods, hasLength(before + 1));
      expect(c.read(logAutosaveProvider).offers, isEmpty);
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.none);
      await closeApp(tester);
    });
  }

  testWidgets('put away, the question waits in the log; no settles it', (
    tester,
  ) async {
    var c = await say(tester, periods([72, 44, 16]), 'heavy flow');
    await tester.binding.handlePopRoute();
    await settleShot(tester);
    expect(find.text('Is this a period?'), findsNothing);
    expect(c.read(logAutosaveProvider).offers.keys, [ShotSeed.today]);
    await closeApp(tester);

    c = await say(tester, periods([72, 44, 16]), 'heavy flow');
    await tapOn(tester, find.text('No, just bleeding'));
    expect(c.read(logAutosaveProvider).offers, isEmpty);
    expect(records(c).periods, hasLength(3));
    await closeApp(tester);
  });

  testWidgets('names the day right after the clocks go forward', (
    tester,
  ) async {
    // Only a zone with this change can show it: run with TZ=Europe/London. The
    // day before is 23 hours long there.
    await openApp(
      tester,
      QuickWordsScreen.route,
      ShotSeed.empty(),
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 3, 30, 9)),
      ],
      height: 2200,
    );
    for (final (words, day) in [
      ('yesterday: headache', 'For yesterday, Sunday 29 March'),
      ('2 days ago: headache', 'For Saturday 28 March'),
    ]) {
      await tester.enterText(_field, words);
      await settleShot(tester, frames: 4);
      expect(find.text(day), findsOneWidget);
    }
    await closeApp(tester);
  });

  testWidgets('a crisis is answered with help and nothing else', (
    tester,
  ) async {
    await openApp(
      tester,
      QuickWordsScreen.route,
      ShotSeed.empty(),
      height: 2200,
    );
    await tester.enterText(_field, 'went to the market');
    await settleShot(tester, frames: 4);
    expect(find.text('Not understood'), findsOneWidget);
    // Kept as a note before the other words were typed.
    await tapOn(tester, key('quick-words-keep-note'));
    expect(find.text('Save 1 entry'), findsOneWidget);
    await tester.enterText(_field, 'I want to die');
    await settleShot(tester, frames: 4);
    expect(find.text('Please talk to someone now'), findsOneWidget);
    expect(find.text('Not understood'), findsNothing);
    expect(find.text('Save 1 entry'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('the log writes first, and shows the new records after', (
    tester,
  ) async {
    final c = await openApp(
      tester,
      AppRoutes.log,
      ShotSeed.empty(),
      height: 3000,
    );
    await tester.tap(key('log-option-flow-Spotting'));
    await tester.pump();
    expect(logToday(c), isNull);
    // Well before the usual moment of saving. Two quick taps open one page.
    final way = key('go-${QuickWordsScreen.route}');
    await tester.tap(way);
    await tester.tap(way);
    await tester.pump(const Duration(milliseconds: 20));
    expect(logToday(c)?.flow, FlowIntensity.spotting);
    await settleShot(tester);
    expect(find.byType(QuickWordsScreen), findsOneWidget);

    await tester.enterText(_field, 'headache, calm');
    await tester.pump();
    await tapOn(tester, key('quick-words-save'));
    await tester.binding.handlePopRoute();
    await settleShot(tester);
    expect(find.byType(QuickWordsScreen), findsNothing);
    expect(find.byType(LogScreen), findsOneWidget);
    expect(logToday(c)!.flow, FlowIntensity.spotting);
    expect(logToday(c)!.symptoms, contains('Headache'));
    expect(
      tester
          .widgetList<ItemDisc>(
            find.byWidgetPredicate(
              (w) => w is ItemDisc && w.label == 'Headache',
            ),
          )
          .first
          .selected,
      isTrue,
    );
    await closeApp(tester);
  });
}
