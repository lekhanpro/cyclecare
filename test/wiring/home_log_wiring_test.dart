import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/courses/presentation/courses_screen.dart';
import 'package:cyclecare/features/health/presentation/medicines_screen.dart';
import 'package:cyclecare/features/patterns/presentation/compare_cycles_screen.dart';
import 'package:cyclecare/features/patterns/presentation/patterns_screen.dart';
import 'package:cyclecare/features/patterns/presentation/your_year_screen.dart';
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/home_year.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/patterns_shots_test.dart' show syncPatterns;
import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';

/// The ways in from Home and the log, in the real app.
void main() {
  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> pump(
    WidgetTester tester,
    Map<String, Object> prefs, {
    List<Override> overrides = const [],
    double height = 4200,
  }) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      prefs: prefs,
      overrides: [...syncPatterns, ...overrides],
      height: height,
    );
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await settleShot(tester);
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));
  DailyLog? logOf(WidgetTester tester, DateTime day) => container(
    tester,
  ).read(cycleTrackerControllerProvider).requireValue.logFor(day);

  Map<String, Object> state(String name) =>
      homeStates().firstWhere((s) => s.$1 == name).$2;

  /// Every tool on the rail, in order. The rail builds only what is near, so
  /// it is drawn along.
  Future<List<String>> tools(WidgetTester tester) async {
    final found = <String>{};
    final rail = find.descendant(
      of: key('home-tools'),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(rail.first).position;
    for (var at = 0.0; ; at += 150) {
      position.jumpTo(at.clamp(0, position.maxScrollExtent));
      await tester.pump();
      for (final e in find.byType(SpringPressable).evaluate()) {
        if (e.widget.key case ValueKey<String>(
          :final value,
        ) when value.startsWith('tool-')) {
          found.add(value.substring(5));
        }
      }
      if (at >= position.maxScrollExtent) break;
    }
    return found.toList();
  }

  Future<void> openTool(WidgetTester tester, String name) async {
    final rail = find.descendant(
      of: key('home-tools'),
      matching: find.byType(Scrollable),
    );
    tester.state<ScrollableState>(rail.first).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(
      key('tool-$name'),
      150,
      scrollable: rail.first,
    );
    // It may still be half behind the edge.
    await tester.ensureVisible(key('tool-$name'));
    await tester.pump();
    await tap(tester, key('tool-$name'));
  }

  group('Tools', () {
    for (final (name, page) in [
      ('relax', RelaxScreen),
      ('courses', CoursesScreen),
      ('patterns', PatternsScreen),
      ('compare', CompareCyclesScreen),
    ]) {
      testWidgets('$name opens its page', (tester) async {
        await pump(tester, homeSeed(cycleDay: 23));
        await openTool(tester, name);
        expect(find.byType(page), findsOneWidget);
        await close(tester);
      });
    }

    testWidgets('after a loss only Relax of the new ones, nothing cyclic', (
      tester,
    ) async {
      await pump(tester, state('after-loss'));
      expect(await tools(tester), [
        'selfCare',
        'relax',
        'partner',
        'health',
        'journal',
        'library',
        'reminders',
        'report',
      ]);
      await openTool(tester, 'relax');
      expect(find.byType(RelaxScreen), findsOneWidget);
      await close(tester);
    });

    for (final name in ['pregnant', 'postpartum']) {
      testWidgets('$name: Relax, and no courses, patterns or comparison', (
        tester,
      ) async {
        await pump(tester, state(name), height: 6000);
        final shown = await tools(tester);
        expect(shown, contains('relax'));
        for (final cyclic in ['courses', 'patterns', 'compare']) {
          expect(shown, isNot(contains(cyclic)));
        }
        await close(tester);
      });
    }

    testWidgets('first period mode: no contraception, pregnancy or courses', (
      tester,
    ) async {
      await pump(
        tester,
        homeSeed(
          cycleDay: 23,
          extra: {
            'cc.stages.first_period.v1': jsonEncode({'version': 1, 'on': true}),
          },
        ),
      );
      final shown = await tools(tester);
      expect(shown, containsAll(['library', 'relax', 'patterns', 'compare']));
      for (final kept in ['contraception', 'pregnancy', 'courses']) {
        expect(shown, isNot(contains(kept)));
      }
      await close(tester);
    });

    for (final name in ['conceive', 'perimenopause']) {
      testWidgets('$name has all four', (tester) async {
        await pump(tester, state(name));
        expect(
          await tools(tester),
          containsAll(['relax', 'courses', 'patterns', 'compare']),
        );
        await close(tester);
      });
    }

    testWidgets('nothing to compare, no comparison', (tester) async {
      await pump(tester, ShotSeed.empty());
      expect(await tools(tester), isNot(contains('compare')));
      await close(tester);
    });
  });

  group('Medicines', () {
    testWidgets('has a row with none due, and it opens the page', (
      tester,
    ) async {
      await pump(tester, ShotSeed.empty());
      expect(find.text('Add one and tick it off here'), findsOneWidget);
      await tap(tester, key('home-medicines'));
      expect(find.byType(MedicinesScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('gives way to the medicine once one is due', (tester) async {
      await pump(tester, {
        ...ShotSeed.empty(),
        'cc.health.medicines.v1': jsonEncode({
          'version': 1,
          'medicines': [
            {'id': 'm1', 'name': 'Iron', 'whenNeeded': true},
          ],
        }),
      });
      expect(find.text('Iron'), findsOneWidget);
      expect(key('home-medicines'), findsNothing);
      await close(tester);
    });
  });

  group('Say it in a sentence', () {
    testWidgets('from Home: saved, and Home shows it', (tester) async {
      await pump(tester, homeSeed(cycleDay: 23));
      await tap(tester, key('home-say'));
      expect(find.byType(QuickWordsScreen), findsOneWidget);
      await tester.enterText(key('quick-words-field'), 'slept 6 hours');
      await tester.pump();
      await tap(tester, key('quick-words-save'));
      expect(logOf(tester, ShotSeed.today)?.sleepHours, 6);
      await tester.binding.handlePopRoute();
      await settleShot(tester);
      expect(find.byType(QuickWordsScreen), findsNothing);
      expect(key('logged-Sleep 6 h'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Home has it for today only', (tester) async {
      await pump(tester, homeSeed(cycleDay: 23));
      final yesterday = addCalendarDays(ShotSeed.today, -1);
      await tap(
        tester,
        find
            .descendant(
              of: find.byType(WeekStrip),
              matching: find.text('${yesterday.day}'),
            )
            .first,
      );
      expect(find.textContaining('Log for '), findsOneWidget);
      expect(key('home-say'), findsNothing);
      await close(tester);
    });

    testWidgets('the log writes first, and shows the new records after', (
      tester,
    ) async {
      await pump(tester, ShotSeed.empty(), height: 844);
      await tap(tester, key('main-nav-log'));
      expect(
        tester.getSize(key('log-say')).height,
        greaterThanOrEqualTo(48),
      );
      expect(find.textContaining('In a sentence, say'), findsNothing);
      await tester.tap(key('log-option-flow-Spotting'));
      await tester.pump();
      expect(logOf(tester, ShotSeed.today), isNull);
      // Well before the usual moment of saving. Two quick taps open one page.
      await tester.tap(key('log-say'));
      await tester.tap(key('log-say'));
      await tester.pump(const Duration(milliseconds: 20));
      expect(logOf(tester, ShotSeed.today)?.flow, FlowIntensity.spotting);
      await settleShot(tester);
      expect(find.byType(QuickWordsScreen), findsOneWidget);

      await tester.enterText(key('quick-words-field'), 'headache, calm');
      await tester.pump();
      await tap(tester, key('quick-words-save'));
      await tester.binding.handlePopRoute();
      await settleShot(tester);
      expect(find.byType(QuickWordsScreen), findsNothing);
      expect(find.byType(LogScreen), findsOneWidget);
      final log = logOf(tester, ShotSeed.today)!;
      expect(log.flow, FlowIntensity.spotting);
      expect(log.symptoms, contains('Headache'));
      // The disc at the top of the log is ticked.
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
      await close(tester);
    });

    testWidgets('on an earlier day the row names it, and those words work', (
      tester,
    ) async {
      await pump(tester, ShotSeed.empty(), height: 844);
      final day = addCalendarDays(ShotSeed.today, -3);
      final app = container(tester);
      await app.read(cycleTrackerControllerProvider.notifier).selectDate(day);
      app.read(appRouterProvider).go(AppRoutes.log);
      await settleShot(tester);
      expect(
        find.text('In a sentence, say “3 days ago” for this day'),
        findsOneWidget,
      );
      await tap(tester, key('log-say'));
      await tester.enterText(key('quick-words-field'), '3 days ago: headache');
      await tester.pump();
      await tap(tester, key('quick-words-save'));
      expect(logOf(tester, day)?.symptoms, ['Headache']);
      expect(logOf(tester, ShotSeed.today), isNull);
      await close(tester);
    });
  });

  group('A positive test', () {
    Map<String, Object> seed({required bool test, required bool hidden}) =>
        homeSeed(
          cycleDay: 33,
          goal: TrackingGoal.tryingToConceive,
          logs: [
            if (test)
              DailyLog(date: ShotSeed.today, pregnancyTest: 'Positive')
            // The same day, with something else that is private.
            else
              DailyLog(date: ShotSeed.today, ovulationTest: 'Negative'),
          ],
          extra: {'cc.log.hide_private.v1': hidden},
        );
    List<String?> words(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(find.byType(Text)))
        text.data ?? text.textSpan?.toPlainText(),
    ];

    testWidgets('leads Home while private sections are shown', (tester) async {
      await pump(tester, seed(test: true, hidden: false));
      expect(key('cycle-dial-centre'), findsNothing);
      await close(tester);
    });

    testWidgets('hidden, Home is the same as with none logged', (tester) async {
      await pump(tester, seed(test: false, hidden: true));
      final without = words(tester);
      expect(key('cycle-dial-centre'), findsOneWidget);
      await close(tester);

      await pump(tester, seed(test: true, hidden: true));
      expect(key('cycle-dial-centre'), findsOneWidget);
      expect(find.textContaining('ositive'), findsNothing);
      expect(words(tester), without);
      await close(tester);
    });
  });

  group('Your year', () {
    Map<String, Object> seed(DateTime today, {Map<String, Object>? extra}) => {
      ...ShotSeed.encode(
        periods: [
          for (final ago in [100, 72, 43, 15])
            CycleEvent(
              id: 'p$ago',
              startDate: addCalendarDays(today, -ago),
              endDate: addCalendarDays(today, 4 - ago),
            ),
        ],
        logs: [
          for (final ago in [20, 12, 3])
            DailyLog(date: addCalendarDays(today, -ago), mood: 'Calm'),
        ],
        preferences: const CyclePreferences(onboardingCompleted: true),
      ),
      ...?extra,
    };
    Future<void> on(
      WidgetTester tester,
      DateTime today, {
      Map<String, Object>? extra,
      Map<String, Object>? prefs,
    }) => pump(
      tester,
      prefs ?? seed(today, extra: extra),
      overrides: [
        clockProvider.overrideWithValue(
          () => today.add(const Duration(hours: 12)),
        ),
      ],
    );
    Map<String, Object> ended(DateTime since, {required bool birth}) => {
      'cc.life.postpartum_since': since.toIso8601String(),
      'cc.life.postpartum_birth': birth,
    };
    final turn = DateTime(2026, 12, 28);

    test('from 15 December to 31 January', () {
      expect(isTurnOfYear(DateTime(2026, 12, 14)), isFalse);
      expect(isTurnOfYear(DateTime(2026, 12, 15)), isTrue);
      expect(isTurnOfYear(DateTime(2027, 1, 31)), isTrue);
      expect(isTurnOfYear(DateTime(2027, 2, 1)), isFalse);
    });

    testWidgets('one row, which opens it', (tester) async {
      await on(tester, turn);
      await tap(tester, key('home-year'));
      expect(find.byType(YourYearScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('not in the rest of the year', (tester) async {
      await on(tester, DateTime(2026, 12, 14));
      expect(key('home-year'), findsNothing);
      await close(tester);
    });

    testWidgets('not before there is anything in it', (tester) async {
      await on(tester, turn, prefs: ShotSeed.empty());
      expect(key('home-year'), findsNothing);
      await close(tester);
    });

    testWidgets('not in the first weeks after a loss, cycles back or not', (
      tester,
    ) async {
      // A period 15 days ago: before the loss, then after it.
      expect(yearRestsAfterLossDays, greaterThan(40));
      for (final ago in [6, 40]) {
        await on(
          tester,
          turn,
          extra: ended(addCalendarDays(turn, -ago), birth: false),
        );
        expect(key('home-year'), findsNothing);
        await close(tester);
      }
    });

    testWidgets('later, once periods are back, it is there', (tester) async {
      await on(
        tester,
        turn,
        extra: ended(addCalendarDays(turn, -70), birth: false),
      );
      expect(key('home-year'), findsOneWidget);
      await close(tester);
    });

    testWidgets('after a birth it is there', (tester) async {
      await on(
        tester,
        turn,
        extra: ended(addCalendarDays(turn, -6), birth: true),
      );
      expect(key('home-year'), findsOneWidget);
      await close(tester);
    });
  });
}
