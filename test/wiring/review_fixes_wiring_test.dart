// The findings of the wiring review: each of these failed before its fix.

import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/courses/application/courses_controller.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/modes/mode_screens.dart';
import 'package:cyclecare/features/onboarding/onboarding_answers.dart';
import 'package:cyclecare/features/onboarding/onboarding_finish.dart';
import 'package:cyclecare/features/patterns/patterns.dart';
import 'package:cyclecare/features/patterns/presentation/patterns_screen.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/settings/settings_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_review_providers.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/history_importer.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_deviations.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/history_import.dart';
import 'package:cyclecare/features/tracking/domain/history_import_plan.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/domain/log_symbols.g.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/pregnancy/fakes.dart' show TestWorld;
import '../shots/patterns_shots_test.dart' show patternsSeed, syncPatterns;
import '../shots/shot_harness.dart';
import '../support/calendar_finders.dart';
import '../support/home_seeds.dart' show homeSeed;

final _today = ShotSeed.today;

DateTime _ago(int days) => addCalendarDays(_today, -days);

Map<String, Object> _ended({required bool birth, int days = 10}) => {
  'cc.life.postpartum_since': _ago(days).toIso8601String(),
  'cc.life.postpartum_birth': birth,
};

const _firstOn = {'cc.stages.first_period.v1': '{"version":1,"on":true}'};

Finder _key(String value) => find.byKey(ValueKey(value));

String _csv(List<int> starts) => [
  'start date,end date',
  for (final ago in starts)
    '${_iso(_ago(ago))},${_iso(_ago(ago > 4 ? ago - 4 : 0))}',
].join('\n');

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

/// Every word on the page, hidden parts of a lazy list aside.
String _words(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? text.textSpan?.toPlainText() ?? '',
].join('\n');

void main() {
  Future<ProviderContainer> open(
    WidgetTester tester,
    String route,
    Map<String, Object> prefs, {
    List<Override> overrides = const [],
    double height = 9000,
    double width = 390,
    double textScale = 1,
    bool dark = false,
  }) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: route,
      prefs: prefs,
      overrides: [...syncPatterns, ...overrides],
      height: height,
      width: width,
      textScale: textScale,
      dark: dark,
    );
    return ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settleShot(tester);
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
  }

  group('bleeding from a file after a birth or loss', () {
    const none = (period: false, pill: false, checkIn: false);

    Future<HistoryPlan> plan(ProviderContainer c, List<int> starts) async {
      final file = await readHistoryStream(
        Stream.value(utf8.encode(_csv(starts))),
        today: _today,
      );
      final data = await c.read(cycleTrackerControllerProvider.future);
      return HistoryPlan(
        file,
        periods: data.periods,
        logs: data.logs,
        today: _today,
      );
    }

    /// First run: the import, then "a pregnancy ended 10 days ago".
    Future<ProviderContainer> firstRun({
      required bool returned,
      List<int> tapped = const [],
      RecentPregnancy recent = RecentPregnancy.ended,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final c = TestWorld(_today).container();
      await c
          .read(historyImporterProvider)
          .run(await plan(c, [146, 118, 90, 8]), useTheirs: false);
      final periods = c.read(cycleTrackerControllerProvider).requireValue;
      final answers = OnboardingAnswers(
        recorded: {for (final p in periods.periods) calendarDay(p.startDate)},
        periodStarts: {for (final ago in tapped) _ago(ago)},
        recent: recent,
        recentDate: _ago(10),
        periodsReturned: returned,
      );
      expect(answers.bleedsToAskAbout, tapped.isEmpty ? [_ago(8)] : isEmpty);
      await finishOnboarding(c, answers, reminders: none, companion: null);
      // What the app decides is what first run showed.
      expect(
        c.read(estimatePolicyProvider).stage,
        answers.policy.stage,
      );
      return c;
    }

    for (final recent in [RecentPregnancy.ended, RecentPregnancy.birth]) {
      test('first run, $recent: estimates wait until it is called a period', () async {
        final c = await firstRun(returned: false, recent: recent);
        final policy = c.read(estimatePolicyProvider);
        expect(policy.pause, EstimatePause.postpartum);
        expect(policy.fertility, isFalse);
        if (recent == RecentPregnancy.ended) {
          expect(c.read(offeredCoursesProvider), isEmpty);
        }
        expect(
          c.read(deviationSuppressionProvider),
          DeviationSuppression.postpartum,
        );
        final data = c.read(cycleTrackerControllerProvider).requireValue;
        expect(data.periods, hasLength(4), reason: 'nothing is lost');

        // The answer is kept after a restart.
        final fresh = TestWorld(_today).container();
        await fresh.read(cycleTrackerControllerProvider.future);
        await fresh.read(postpartumProvider.future);
        expect(
          fresh.read(estimatePolicyProvider).pause,
          EstimatePause.postpartum,
        );
        // A period recorded by the person does say cycles are back.
        await fresh
            .read(cycleTrackerControllerProvider.notifier)
            .startPeriod(_today, decision: null);
        final after = fresh.read(cycleTrackerControllerProvider).requireValue;
        if (after.periods.length == 5) {
          expect(
            fresh.read(estimatePolicyProvider).pause,
            EstimatePause.none,
          );
        }
      });
    }

    test('first run: a yes, or a start marked by hand, ends the pause', () async {
      final yes = await firstRun(returned: true);
      expect(yes.read(estimatePolicyProvider).stage, LifeStage.cycling);
      final marked = await firstRun(returned: false, tapped: [8]);
      expect(marked.read(estimatePolicyProvider).stage, LifeStage.cycling);
    });

    test('Settings: the same rule, and undo leaves nothing behind', () async {
      SharedPreferences.setMockInitialValues(_ended(birth: false));
      final c = TestWorld(_today).container();
      final importer = c.read(historyImporterProvider);
      var record = await importer.run(
        await plan(c, [90, 8]),
        useTheirs: false,
      );
      expect(
        c.read(estimatePolicyProvider).pause,
        EstimatePause.postpartum,
      );
      expect(
        c.read(postpartumProvider).requireValue!.notReturns,
        hasLength(1),
      );
      await importer.undo(record);
      expect(c.read(postpartumProvider).requireValue!.notReturns, isEmpty);

      record = await importer.run(
        await plan(c, [90, 8]),
        useTheirs: false,
        periodsReturned: true,
      );
      expect(record.added, hasLength(2));
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.none);
    });

    testWidgets('the import asks before it adds, and takes a yes', (
      tester,
    ) async {
      for (final yes in [false, true]) {
        final c = await open(
          tester,
          AppRoutes.settings,
          {...ShotSeed.empty(), ..._ended(birth: false)},
          overrides: [
            csvTextPickerProvider.overrideWithValue(() async => _csv([90, 8])),
          ],
          height: 6000,
        );
        await tap(tester, find.text('Bring your history'));
        await tap(tester, _key('import-choose'));
        expect(find.text('Was this a period?'), findsOneWidget);
        expect(find.textContaining('after your pregnancy ended'), findsOne);
        if (yes) await tap(tester, find.text('Yes'));
        await tap(tester, _key('import-add'));
        expect(
          c.read(cycleTrackerControllerProvider).requireValue.periods,
          hasLength(2),
        );
        expect(
          c.read(estimatePolicyProvider).pause,
          yes ? EstimatePause.none : EstimatePause.postpartum,
        );
        await close(tester);
      }
    });

    testWidgets('nothing is asked without a birth or loss, or about bleeding '
        'before it', (tester) async {
      for (final (prefs, starts) in [
        (<String, Object>{}, [90, 8]),
        (_ended(birth: false), [90, 40]),
      ]) {
        await open(
          tester,
          AppRoutes.settings,
          {...ShotSeed.empty(), ...prefs},
          overrides: [
            csvTextPickerProvider.overrideWithValue(() async => _csv(starts)),
          ],
        );
        await tap(tester, find.text('Bring your history'));
        await tap(tester, _key('import-choose'));
        expect(_key('import-found'), findsOneWidget);
        expect(_key('periods-returned'), findsNothing);
        await close(tester);
      }
    });

    testWidgets('first run asks on the page about the pregnancy, and a birth '
        'needs a rough day', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final seeded = TestWorld(_today).container();
      await seeded
          .read(historyImporterProvider)
          .run(await plan(seeded, [90, 0]), useTheirs: false);
      final prefs = await SharedPreferences.getInstance();
      final c = await open(tester, '/onboarding', {
        for (final key in prefs.getKeys()) key: prefs.get(key)!,
      }, height: 2400);
      Future<void> go() => tap(tester, find.text('Continue'));
      await tap(tester, _key('goal-trackPeriods'));
      for (var i = 0; i < 4; i++) {
        await go();
      }
      expect(find.text('Does any of this apply?'), findsOneWidget);
      await tap(tester, find.text('I gave birth'));
      await go();
      expect(find.text('Does any of this apply?'), findsOneWidget);
      expect(_key('periods-returned'), findsNothing);
      // The first of last month is always before the bleed of today.
      final semantics = tester.ensureSemantics();
      await tap(
        tester,
        find.bySemanticsLabel(RegExp('^Previous month')).hitTestable(),
      );
      semantics.dispose();
      await tapCalendarDay(
        tester,
        DateTime(_today.year, _today.month - 1, 1),
      );
      await settleShot(tester);
      expect(find.text('Was this a period?'), findsOneWidget);
      while (find.text('Open CycleCare').evaluate().isEmpty) {
        await go();
      }
      expect(find.text('Your first estimate'), findsNothing);
      await tap(tester, find.text('Open CycleCare'));
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
      final birth = c.read(postpartumRecordsProvider).requireValue.birth!;
      expect(birth.day, 1);
      expect(birth.isBefore(_today), isTrue);
      await close(tester);
    });

    test('a birth without a day saves no birth date', () async {
      SharedPreferences.setMockInitialValues({});
      final c = TestWorld(_today).container();
      await finishOnboarding(
        c,
        const OnboardingAnswers(recent: RecentPregnancy.birth),
        reminders: none,
        companion: null,
      );
      expect((await c.read(postpartumRecordsProvider.future)).birth, isNull);
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
    });
  });

  group('say it in a sentence', () {
    Map<String, Object> seed(List<int> starts, [Map<String, Object>? extra]) =>
        {
          ...ShotSeed.encode(
            periods: [
              for (final ago in starts)
                CycleEvent(
                  id: 'p$ago',
                  startDate: _ago(ago),
                  endDate: _ago(ago - 4),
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
    ) async {
      final c = await open(
        tester,
        QuickWordsScreen.route,
        prefs,
        height: 2200,
      );
      await tester.enterText(_key('quick-words-field'), 'heavy flow');
      await settleShot(tester, frames: 4);
      await tap(tester, _key('quick-words-save'));
      return c;
    }

    for (final (name, prefs) in [
      ('mid-cycle', () => seed([72, 44, 16])),
      ('after a loss', () => seed([90], _ended(birth: false, days: 40))),
      ('after a birth', () => seed([330], _ended(birth: true, days: 60))),
    ]) {
      testWidgets('$name bleeding asks whether it is a period', (tester) async {
        final c = await say(tester, prefs());
        int periods() =>
            c.read(cycleTrackerControllerProvider).requireValue.periods.length;
        final before = periods();
        expect(find.text('Is this a period?'), findsOneWidget);
        await tap(tester, find.text('Yes, a period'));
        expect(periods(), before + 1);
        expect(c.read(logAutosaveProvider).offers, isEmpty);
        expect(c.read(estimatePolicyProvider).pause, EstimatePause.none);
        await close(tester);
      });
    }

    testWidgets('put away, the question waits in the log; no settles it', (
      tester,
    ) async {
      var c = await say(tester, seed([72, 44, 16]));
      await tester.binding.handlePopRoute();
      await settleShot(tester);
      expect(find.text('Is this a period?'), findsNothing);
      expect(c.read(logAutosaveProvider).offers.keys, [_today]);
      await close(tester);

      c = await say(tester, seed([72, 44, 16]));
      await tap(tester, find.text('No, just bleeding'));
      expect(c.read(logAutosaveProvider).offers, isEmpty);
      expect(
        c.read(cycleTrackerControllerProvider).requireValue.periods,
        hasLength(3),
      );
      await close(tester);
    });

    testWidgets('names the day right after the clocks go forward', (
      tester,
    ) async {
      // Only a zone with this change can show it: run with TZ=Europe/London.
      // The day before is 23 hours long there.
      await open(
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
        await tester.enterText(_key('quick-words-field'), words);
        await settleShot(tester, frames: 4);
        expect(find.text(day), findsOneWidget);
      }
      await tap(tester, _key('quick-words-save'));
      expect(
        find.textContaining('saved for saturday 28 march'),
        findsOneWidget,
      );
      await close(tester);
    });
  });

  group('Insights', () {
    final cyclic = RegExp(
      'cycle|period|fertil|ovulat|pregnan|baby|babies',
      caseSensitive: false,
    );

    testWidgets('after a loss has nothing about cycles, nor has the page '
        'behind its card', (tester) async {
      final c = await open(tester, '/insights', {
        ...patternsSeed(),
        ..._ended(birth: false, days: 0),
        'cc.log.hide_private.v1': true,
      });
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
      expect(find.text('Everything you recorded before is kept.'), findsOne);
      expect(_key('insights-report'), findsOneWidget);
      expect(_key('insights-cycle-review'), findsNothing);
      expect(find.byType(YourYearCard), findsOneWidget);
      expect(_words(tester), isNot(matches(cyclic)));
      await tap(tester, find.byType(PatternsCard));
      expect(find.byType(PatternsScreen), findsOneWidget);
      expect(find.text('How this is worked out'), findsOneWidget);
      final page = [
        for (final text in tester.widgetList<Text>(
          find.descendant(
            of: find.byType(PatternsScreen),
            matching: find.byType(Text),
          ),
        ))
          text.data ?? '',
      ].join('\n');
      expect(page, isNot(matches(cyclic)));
      await close(tester);
    });

    testWidgets('after a loss a short history is not asked for more', (
      tester,
    ) async {
      for (final prefs in [
        homeSeed(cycleDay: 23, extra: _ended(birth: false, days: 6)),
        {...ShotSeed.empty(), ..._ended(birth: false, days: 6)},
      ]) {
        await open(tester, '/insights', prefs);
        expect(find.text('Everything you recorded before is kept.'), findsOne);
        expect(_words(tester), isNot(matches(cyclic)));
        await close(tester);
      }
    });

    testWidgets('in pregnancy the page behind the card leaves cycles out, and '
        'otherwise it does not', (tester) async {
      for (final pregnant in [true, false]) {
        await open(tester, PatternRoutes.patterns, {
          ...patternsSeed(),
          if (pregnant) 'cc.preg.active': true,
        });
        expect(find.text('How this is worked out'), findsOneWidget);
        expect(
          find.textContaining('follow your cycle'),
          pregnant ? findsNothing : findsOneWidget,
        );
        await close(tester);
      }
    });

    testWidgets('the cards line up with the rows of other cards', (
      tester,
    ) async {
      for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
        await open(
          tester,
          '/insights',
          patternsSeed(),
          width: width,
          textScale: scale,
          height: 24000,
        );
        for (final type in [CompareCyclesCard, PatternsCard, YourYearCard]) {
          final card = tester.getRect(find.byType(type));
          final picture = tester.getRect(
            find.descendant(
              of: find.byType(type),
              matching: find.byType(AppSymbol),
            ),
          );
          final title = tester.getRect(
            find
                .descendant(of: find.byType(type), matching: find.byType(Text))
                .first,
          );
          expect(picture.left - card.left, greaterThanOrEqualTo(16));
          expect(title.left - card.left, greaterThanOrEqualTo(16));
        }
        await close(tester);
      }
    });
  });

  group('first period mode', () {
    testWidgets('the Library offers nothing about sex, contraception or '
        'pregnancy, and search still finds it', (tester) async {
      await open(tester, AppRoutes.education, {
        ...patternsSeed(),
        ..._firstOn,
      });
      expect(find.text('Cycle basics'), findsWidgets);
      final banned = RegExp(
        'fertil|contracept|pregnan|sexual',
        caseSensitive: false,
      );
      expect(_words(tester), isNot(matches(banned)));
      for (final subject in kNotOffered) {
        expect(_key('subject-$subject'), findsNothing);
      }
      await tester.enterText(find.byType(TextField), 'emergency contraception');
      await settleShot(tester);
      expect(find.text('Emergency Contraception'), findsOneWidget);
      await close(tester);

      await open(tester, AppRoutes.education, patternsSeed());
      expect(find.byType(EducationScreen), findsOneWidget);
      expect(_key('subject-fertility'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Settings leaves out Contraception and Pregnancy, unless a '
        'method is recorded', (tester) async {
      for (final (extra, contraception, pregnancy) in [
        (<String, Object>{}, true, true),
        (_firstOn, false, false),
        (
          {..._firstOn, 'cc.bc.method': BirthControlMethod.implant.name},
          true,
          false,
        ),
      ]) {
        await open(tester, AppRoutes.settings, {
          ...ShotSeed.empty(),
          ...extra,
        }, height: 5000);
        expect(find.byType(SettingsScreen), findsOneWidget);
        Matcher shown(bool on) => on ? findsOneWidget : findsNothing;
        Finder row(String title) => find.widgetWithText(ListRow, title);
        expect(row('Contraception'), shown(contraception));
        expect(row('Pregnancy'), shown(pregnancy));
        await tap(tester, _key('settings-search'));
        await tester.enterText(find.byType(TextField), 'due date');
        await settleShot(tester);
        expect(row('Pregnancy'), shown(pregnancy));
        await tester.enterText(find.byType(TextField), 'birth control');
        await settleShot(tester);
        expect(row('Contraception'), shown(contraception));
        await close(tester);
      }
    });
  });

  testWidgets('Relax promises the page its movement row opens', (tester) async {
    for (final (prefs, suits) in [
      (<String, Object>{}, true),
      (<String, Object>{'cc.preg.active': true}, false),
      (_ended(birth: true), false),
      (_ended(birth: false), false),
    ]) {
      await open(tester, '/relax', {...ShotSeed.empty(), ...prefs});
      expect(find.byType(RelaxScreen), findsOneWidget);
      expect(find.textContaining('Four easy'), suits ? findsOne : findsNothing);
      final row = find.text(suits ? 'Gentle movement' : 'Move a little');
      await tap(tester, row);
      expect(find.byType(RelaxScreen).hitTestable(), findsNothing);
      if (!suits) expect(find.text('Move a little'), findsWidgets);
      await close(tester);
    }
  });

  testWidgets('My dashboard opens from the You page', (tester) async {
    await open(tester, AppRoutes.settings, {
      ...ShotSeed.empty(),
      ..._firstOn,
    }, height: 5000);
    await tap(tester, _key('open-dashboard'));
    expect(find.byType(ModeDashboardScreen), findsOneWidget);
    expect(_key('open-first-period'), findsOneWidget);
    await close(tester);
  });

  testWidgets('trying to conceive: its pages have a heading, and the year '
      'comes after them', (tester) async {
    await open(
      tester,
      AppRoutes.home,
      homeSeed(
        cycleDay: 9,
        goal: TrackingGoal.tryingToConceive,
        logs: [
          for (var ago = 1; ago < 4; ago++)
            DailyLog(date: _ago(ago), moods: const ['Calm']),
        ],
      ),
      overrides: [
        clockProvider.overrideWithValue(
          () => _today.add(const Duration(hours: 9)),
        ),
      ],
    );
    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(find.text('Trying to conceive'), findsOneWidget);
    expect(
      y(find.text('Trying to conceive')),
      lessThan(y(_key('open-fertility-chart'))),
    );
    final year = _key('home-year');
    if (year.evaluate().isNotEmpty) {
      expect(y(year), greaterThan(y(_key('open-fertility-chart'))));
    }
    await close(tester);
  });

  testWidgets('one picture for one page', (tester) async {
    Set<String> symbols(Finder of) => {
      for (final s in tester.widgetList<AppSymbol>(
        find.descendant(of: of, matching: find.byType(AppSymbol)),
      ))
        s.name,
    };
    await open(tester, '/insights', patternsSeed());
    expect(symbols(find.byType(CompareCyclesCard)), {'compare_cycles'});
    expect(symbols(find.byType(PatternsCard)), {'patterns'});
    expect(symbols(find.byType(YourYearCard)), {'year_story'});
    expect(symbols(_key('insights-cycle-review')), {'year_review'});
    expect(find.text('Cycle review'), findsOneWidget);
    expect(find.text('Your year as a story'), findsOneWidget);
    await close(tester);

    await open(tester, AppRoutes.settings, ShotSeed.empty(), height: 5000);
    final history = find.widgetWithText(ListRow, 'Bring your history');
    expect(symbols(history), {'bring_history'});
    expect(
      SettingsSection.data.symbolOf('Bring your history'),
      'bring_history',
    );
    await close(tester);
    expect(logSymbols.values, isNot(contains('bring_history')));
  });

  testShot('the changed pages', (tester) async {
    final preg = {
      ...ShotSeed.empty(),
      'cc.preg.active': true,
      'cc.preg.dueDate': addCalendarDays(_today, 70).toIso8601String(),
    };
    for (final (name, route, prefs, height) in [
      ('settings', AppRoutes.settings, ShotSeed.empty(), 3000.0),
      (
        'insights-loss',
        '/insights',
        {...patternsSeed(), ..._ended(birth: false, days: 0)},
        1500.0,
      ),
      ('insights', '/insights', patternsSeed(), 5600.0),
      ('pregnant', AppRoutes.home, preg, 4800.0),
    ]) {
      for (final (kind, width, scale, dark) in [
        ('light', 390.0, 1.0, false),
        ('dark', 390.0, 1.0, true),
        ('large', 320.0, 2.0, false),
      ]) {
        await open(
          tester,
          route,
          prefs,
          height: height * (scale == 2 ? 2 : 1),
          width: width,
          textScale: scale,
          dark: dark,
        );
        await captureShot(tester, 'review-$name-$kind');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
    await open(
      tester,
      AppRoutes.settings,
      {...ShotSeed.empty(), ..._ended(birth: false)},
      overrides: [
        csvTextPickerProvider.overrideWithValue(() async => _csv([90, 8])),
      ],
      height: 3400,
    );
    await tap(tester, find.text('Bring your history'));
    await tap(tester, _key('import-choose'));
    await captureShot(tester, 'review-import-loss');
  });
}

/// Subjects first period mode leaves off the Library's chips.
const kNotOffered = [
  'fertility',
  'contraception',
  'sexualHealth',
  'pregnancy',
];
