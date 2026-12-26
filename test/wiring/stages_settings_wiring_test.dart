import 'dart:convert';

import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/modes/mode_screens.dart';
import 'package:cyclecare/features/onboarding/onboarding_answers.dart';
import 'package:cyclecare/features/onboarding/onboarding_finish.dart';
import 'package:cyclecare/features/onboarding/onboarding_result.dart';
import 'package:cyclecare/features/onboarding/onboarding_screen.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/settings/data_settings_screen.dart';
import 'package:cyclecare/features/settings/presentation/predictions_settings_page.dart';
import 'package:cyclecare/features/settings/settings_screen.dart';
import 'package:cyclecare/features/stages/application/first_period_controller.dart';
import 'package:cyclecare/features/stages/presentation/after_birth_screen.dart';
import 'package:cyclecare/features/stages/presentation/baby_movements_screen.dart';
import 'package:cyclecare/features/stages/presentation/fertility_chart_screen.dart';
import 'package:cyclecare/features/stages/presentation/first_period_screen.dart';
import 'package:cyclecare/features/stages/presentation/pregnancy_checklist_screen.dart';
import 'package:cyclecare/features/stages/presentation/pregnancy_foods_screen.dart';
import 'package:cyclecare/features/stages/presentation/two_week_wait_screen.dart';
import 'package:cyclecare/features/stages/stage_routes.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/history_importer.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../features/pregnancy/fakes.dart' show TestWorld, period, seed, tapOn;
import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

/// The ways in from the life stage pages, first run and Settings: each opens
/// its page, and is not there where it must not be.
void main() {
  // The prediction engine reads the real clock, so these follow it.
  final today = calendarDay(DateTime.now());

  final cycles = [
    for (var i = 0; i < 4; i++) period(addCalendarDays(today, -9 - i * 28)),
  ];
  Map<String, Object> pregnant(int week) => {
    'cc.preg.active': true,
    'cc.preg.dueDate': addCalendarDays(today, 280 - week * 7).toIso8601String(),
  };
  Map<String, Object> ended({required bool birth, int days = 10}) => {
    'cc.life.postpartum_since': addCalendarDays(today, -days).toIso8601String(),
    'cc.life.postpartum_birth': birth,
  };
  const firstOn = {'cc.stages.first_period.v1': '{"version":1,"on":true}'};

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget screen, {
    double height = 6000,
    double width = 390,
    double scale = 1,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = TestWorld(today.add(const Duration(hours: 10))).container(
      [
        notificationServiceProvider.overrideWithValue(
          NotificationService(gateway: FakeNotificationGateway()),
        ),
        ...overrides,
      ],
    );
    await container.read(cycleTrackerControllerProvider.future);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => screen),
        for (final path in ['/mode-introduction', '/home', '/pregnancy'])
          GoRoute(
            path: path,
            builder: (_, __) => Scaffold(body: Text('Page $path')),
          ),
        ...stageRoutes,
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light(const Color(0xff79516a)),
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(scale),
            ),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Finder way(String key) => find.byKey(ValueKey(key));
  final chart = way('open-fertility-chart');
  final wait = way('open-two-week-wait');

  void expectNoStageTools() {
    for (final key in [
      'open-fertility-chart',
      'open-two-week-wait',
      'open-movement-diary',
      'open-pregnancy-checklist',
      'open-pregnancy-foods',
      'open-after-birth',
    ]) {
      expect(way(key), findsNothing, reason: key);
    }
  }

  group('trying to conceive', () {
    for (final (name, finder, page) in [
      ('the fertility chart', chart, FertilityChartScreen),
      ('waiting to test', wait, TwoWeekWaitScreen),
    ]) {
      testWidgets('$name opens', (tester) async {
        seed(goal: TrackingGoal.tryingToConceive, periods: cycles);
        await pump(tester, const ModeDashboardScreen());
        await tapOn(tester, finder);
        expect(find.byType(page), findsOneWidget);
      });
    }

    testWidgets('neither is there while private is hidden', (tester) async {
      seed(
        goal: TrackingGoal.tryingToConceive,
        periods: cycles,
        extra: {LogPreferenceKeys.hidePrivate: true},
      );
      final c = await pump(tester, const ModeDashboardScreen());
      expect(find.text('Estimated fertile days'), findsOneWidget);
      expect(chart, findsNothing);
      expect(wait, findsNothing);
      await c.read(logPrivacyProvider.notifier).set(false);
      await tester.pumpAndSettle();
      expect(chart, findsOneWidget);
    });

    testWidgets('no waiting to test on the days a period begins', (
      tester,
    ) async {
      seed(
        goal: TrackingGoal.tryingToConceive,
        periods: [period(today), period(addCalendarDays(today, -28))],
      );
      await pump(tester, const ModeDashboardScreen());
      expect(find.text('Not this month'), findsOneWidget);
      expect(chart, findsOneWidget);
      expect(wait, findsNothing);
    });

    testWidgets('after a loss the dashboard is support and nothing else', (
      tester,
    ) async {
      seed(
        goal: TrackingGoal.tryingToConceive,
        periods: [period(addCalendarDays(today, -90))],
        extra: ended(birth: false),
      );
      await pump(tester, const ModeDashboardScreen());
      expect(find.text('Miscarriage UK'), findsOneWidget);
      expectNoStageTools();
      expect(find.textContaining(RegExp('fertil|conceive|baby|cycle',
          caseSensitive: false)), findsNothing);
    });

    testWidgets('first period mode shows none of it, whatever the goal', (
      tester,
    ) async {
      seed(
        goal: TrackingGoal.tryingToConceive,
        periods: cycles,
        extra: firstOn,
      );
      await pump(tester, const ModeDashboardScreen());
      expectNoStageTools();
      expect(find.textContaining(RegExp('fertil|conceive|contracepti|ovulat',
          caseSensitive: false)), findsNothing);
      await tapOn(tester, way('open-first-period'));
      expect(find.byType(FirstPeriodScreen), findsOneWidget);
    });
  });

  group('pregnancy', () {
    for (final (key, page) in [
      ('open-movement-diary', BabyMovementsScreen),
      ('open-pregnancy-checklist', PregnancyChecklistScreen),
      ('open-pregnancy-foods', PregnancyFoodsScreen),
    ]) {
      testWidgets('$key opens its page', (tester) async {
        seed(goal: TrackingGoal.pregnancy, extra: pregnant(30));
        await pump(tester, const PregnancyScreen());
        await tapOn(tester, way(key));
        expect(find.byType(page), findsOneWidget);
      });
    }

    testWidgets('the diary waits for 16 weeks, the rest does not', (
      tester,
    ) async {
      seed(goal: TrackingGoal.pregnancy, extra: pregnant(15));
      await pump(tester, const PregnancyScreen());
      expect(way('open-movement-diary'), findsNothing);
      expect(way('open-pregnancy-checklist'), findsOneWidget);
      expect(way('open-pregnancy-foods'), findsOneWidget);
    });

    testWidgets('when to call comes before the diary, and old notes stay', (
      tester,
    ) async {
      seed(
        goal: TrackingGoal.pregnancy,
        extra: {
          ...pregnant(30),
          'cc.preg.movement.v1': jsonEncode({
            'version': 1,
            'notes': [
              for (var i = 1; i <= 5; i++)
                {
                  'id': 'mv$i',
                  'at': addCalendarDays(today, -i).toIso8601String(),
                  'text': 'Old note $i',
                },
            ],
          }),
        },
      );
      await pump(tester, const PregnancyScreen());
      double y(Finder f) => tester.getTopLeft(f).dy;
      final advice = find.textContaining('call your maternity unit straight');
      expect(y(advice), lessThan(y(way('movement-different'))));
      expect(
        y(way('movement-different')),
        lessThan(y(way('open-movement-diary'))),
      );
      expect(find.text('Add a note'), findsNothing, reason: 'one place');
      expect(find.text('Old note 3'), findsOneWidget);
      expect(find.text('Old note 4'), findsNothing);
      await tapOn(tester, find.text('All 5 earlier notes'));
      expect(find.text('Old note 5'), findsOneWidget);
    });

    testWidgets('a loss takes every way in away at once', (tester) async {
      seed(goal: TrackingGoal.pregnancy, extra: pregnant(20));
      final c = await pump(tester, const PregnancyScreen());
      expect(way('open-movement-diary'), findsOneWidget);
      await c.read(pregnancyProvider.notifier).endWithoutBirth(today);
      await tester.pumpAndSettle();
      expectNoStageTools();
    });
  });

  group('after a birth', () {
    testWidgets('feeds, nappies and recovery open', (tester) async {
      seed(extra: pregnant(39));
      final c = await pump(tester, const PregnancyScreen());
      expect(way('open-after-birth'), findsNothing);
      await c.read(pregnancyProvider.notifier).endWithBirth(today);
      await tester.pumpAndSettle();
      await tapOn(tester, way('open-after-birth'));
      expect(find.byType(AfterBirthScreen), findsOneWidget);
      expect(find.text('Nothing to show here now'), findsNothing);
    });

    for (final recent in [RecentPregnancy.birth, RecentPregnancy.ended]) {
      testWidgets('answered at first run: ${recent.name}', (tester) async {
        seed();
        final c = await pump(tester, const PregnancyScreen());
        final saved = finishOnboarding(
          c,
          OnboardingAnswers(
            recent: recent,
            recentDate: addCalendarDays(today, -20),
          ),
          reminders: (period: false, pill: false, checkIn: false),
          companion: null,
        );
        await tester.pumpAndSettle();
        await saved;
        await tester.pumpAndSettle();
        if (recent == RecentPregnancy.ended) {
          expect(find.text('Miscarriage UK'), findsOneWidget);
          expectNoStageTools();
          return;
        }
        await tapOn(tester, way('open-after-birth'));
        expect(find.byType(AfterBirthScreen), findsOneWidget);
        expect(find.text('Nothing to show here now'), findsNothing);
      });
    }

    testWidgets('never after a loss', (tester) async {
      seed(extra: ended(birth: false));
      await pump(tester, const PregnancyScreen());
      expect(find.text('Miscarriage UK'), findsOneWidget);
      expectNoStageTools();
    });
  });

  group('first period mode in Settings', () {
    final card = way('goal-firstPeriods');
    bool chosen(WidgetTester t, Finder f) => t.widget<PictureChoice>(f).selected;

    testWidgets('is chosen with the goal cards, and opens its page', (
      tester,
    ) async {
      seed(goal: TrackingGoal.tryingToConceive, periods: cycles);
      final c = await pump(tester, const SettingsScreen());
      expect(chosen(tester, card), isFalse);
      expect(find.text('First period mode'), findsNothing);
      await tapOn(tester, card);
      await tester.tap(find.text('Keep current mode'));
      await tester.pumpAndSettle();
      expect(c.read(firstPeriodModeOnProvider), isFalse);

      await tapOn(tester, card);
      await tester.tap(find.text('Confirm switch'));
      await tester.pumpAndSettle();
      expect(find.byType(FirstPeriodScreen), findsOneWidget);
      final policy = c.read(estimatePolicyProvider);
      expect(policy.firstPeriods, isTrue);
      expect(policy.fertility, isFalse);
      expect(policy.late, isFalse);
      final data = c.read(cycleTrackerControllerProvider).requireValue;
      expect(data.preferences.goal, TrackingGoal.trackPeriods);
      expect(data.periods, hasLength(4), reason: 'records stay');
    });

    testWidgets('another goal turns it off, also the one under it', (
      tester,
    ) async {
      seed(extra: firstOn);
      final c = await pump(tester, const SettingsScreen());
      final track = way('goal-trackPeriods');
      expect(chosen(tester, card), isTrue);
      expect(chosen(tester, track), isFalse);
      await tapOn(tester, track);
      await tester.tap(find.text('Confirm switch'));
      await tester.pumpAndSettle();
      expect(c.read(firstPeriodModeOnProvider), isFalse);
      expect(c.read(estimatePolicyProvider).firstPeriods, isFalse);
    });

    testWidgets('its row opens the page with the switch', (tester) async {
      seed(extra: firstOn);
      final c = await pump(tester, const SettingsScreen());
      await tapOn(tester, find.text('First period mode'));
      expect(find.byType(FirstPeriodScreen), findsOneWidget);
      await tapOn(tester, find.byType(DragSwitch));
      expect(c.read(firstPeriodModeOnProvider), isFalse);
    });

    for (final (name, extra) in [
      ('pregnancy', pregnant(20)),
      ('birth', ended(birth: true)),
      ('loss', ended(birth: false)),
    ]) {
      testWidgets('is not offered in or after a $name', (tester) async {
        seed(extra: extra);
        await pump(tester, const SettingsScreen());
        expect(way('goal-trackPeriods'), findsOneWidget);
        expect(card, findsNothing);
      });
    }

    testWidgets('takes the fertility rows out of Predictions', (tester) async {
      seed(extra: firstOn);
      await pump(tester, const PredictionsSettingsPage());
      expect(find.text('Estimate my next period'), findsOneWidget);
      expect(find.text('Fertile window'), findsNothing);
      expect(find.text('Ovulation day'), findsNothing);
      expect(find.text('Luteal phase'), findsNothing);
    });
  });

  Future<void> next(WidgetTester tester, [String label = 'Continue']) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  group('first run', () {
    testWidgets('first period mode asks only for dates and is saved', (
      tester,
    ) async {
      seed();
      final c = await pump(tester, const OnboardingScreen(), height: 1600);
      await tapOn(tester, way('goal-firstPeriods'));
      await next(tester);
      expect(find.text('Has your first period come?'), findsOneWidget);
      await next(tester);
      expect(find.text('Shall we remind you?'), findsOneWidget);
      expect(find.text('Before my period'), findsNothing);
      await next(tester);
      await next(tester);
      expect(find.textContaining('Estimates start once'), findsOneWidget);
      expect(find.textContaining('contraception'), findsNothing);
      await next(tester, 'Open CycleCare');
      expect(find.text('Page /home'), findsOneWidget);
      expect(c.read(firstPeriodModeOnProvider), isTrue);
      expect(c.read(estimatePolicyProvider).fertility, isFalse);
    });

    testWidgets('another goal leaves it off, with every question', (
      tester,
    ) async {
      seed();
      final c = await pump(tester, const OnboardingScreen(), height: 1600);
      await tapOn(tester, way('goal-firstPeriods'));
      await tapOn(tester, way('goal-trackPeriods'));
      await next(tester);
      expect(find.text('When did your last period start?'), findsOneWidget);
      await next(tester);
      expect(find.text('What is usual for you?'), findsOneWidget);
      while (find.text('Open CycleCare').evaluate().isEmpty) {
        await next(tester);
      }
      await next(tester, 'Open CycleCare');
      expect(c.read(firstPeriodModeOnProvider), isFalse);
    });

    test('choosing it drops answers it does not ask for', () {
      final answers = OnboardingAnswers(
        goal: TrackingGoal.tryingToConceive,
        method: BirthControlMethod.implant,
        recent: RecentPregnancy.ended,
        pcos: true,
        cycleLength: 40,
        periodStarts: {addCalendarDays(today, -9)},
      ).withFirstPeriods();
      expect(answers.goal, TrackingGoal.trackPeriods);
      expect(answers.method, BirthControlMethod.none);
      expect(answers.hasSituation, isFalse);
      expect(answers.cycleLength, isNull);
      expect(answers.periodStarts, hasLength(1));
      expect(describeFirstEstimate(answers, today).headline, isNull);
      final four = answers.copyWith(
        periodStarts: {for (final p in cycles) p.startDate},
      );
      expect(four.policy.fertility, isFalse);
      expect(describeFirstEstimate(four, today).headline, isNotNull);
    });

    test('a repeat of first run without it turns it off', () async {
      seed(extra: firstOn);
      final c = TestWorld(today).container();
      await finishOnboarding(
        c,
        const OnboardingAnswers(),
        reminders: (period: false, pill: false, checkIn: false),
        companion: null,
      );
      expect(c.read(firstPeriodModeOnProvider), isFalse);
    });
  });

  group('bring your history', () {
    /// Three periods of three days each, as a Clue file.
    final clue = jsonEncode([
      for (final start in [9, 37, 65])
        for (var d = 0; d < 3; d++)
          {
            'date': addCalendarDays(
              today,
              d - start,
            ).toIso8601String().substring(0, 10),
            'type': 'period',
            'value': {'option': 'medium'},
          },
    ]);
    final picker = importFilePickerProvider.overrideWithValue(
      () async => ImportPick('a.json', () => Stream.value(utf8.encode(clue))),
    );

    Future<void> import(WidgetTester tester) async {
      await tester.tap(way('import-choose'));
      await tester.pumpAndSettle();
      await tester.tap(way('import-add'));
      await tester.pumpAndSettle();
    }

    testWidgets('from Your data, and its undo is still there later', (
      tester,
    ) async {
      seed();
      final c = await pump(
        tester,
        const DataSettingsScreen(),
        overrides: [picker],
      );
      final row = find.widgetWithText(ListRow, 'Bring your history');
      final subtitle = tester.widget<ListRow>(row).subtitle!;
      for (final app in ['Clue', 'Flo', 'Apple Health', 'Samsung', 'CSV']) {
        expect(subtitle, contains(app));
      }
      await tapOn(tester, row);
      expect(find.byType(PeriodImportScreen), findsOneWidget);
      await import(tester);
      List<CycleEvent> periods() =>
          c.read(cycleTrackerControllerProvider).requireValue.periods;
      expect(periods(), hasLength(3));

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapOn(tester, row);
      await tester.tap(way('import-undo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo import'));
      await tester.pumpAndSettle();
      expect(periods(), isEmpty);
      expect(await c.read(lastHistoryImportProvider.future), isNull);
    });

    testWidgets('from the You page', (tester) async {
      seed();
      await pump(tester, const SettingsScreen());
      await tapOn(tester, find.text('Bring your history'));
      expect(find.byType(PeriodImportScreen), findsOneWidget);
    });

    testWidgets('from first run, where it feeds the first estimate', (
      tester,
    ) async {
      seed();
      final c = await pump(
        tester,
        const OnboardingScreen(),
        height: 1600,
        overrides: [picker],
      );
      await tapOn(tester, way('goal-trackPeriods'));
      await next(tester);
      await tapOn(tester, way('onboarding-import'));
      await import(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('3 periods are in your history'), findsOne);
      await next(tester);
      expect(find.textContaining('28, 28 days apart'), findsOneWidget);
      while (find.text('Open CycleCare').evaluate().isEmpty) {
        await next(tester);
      }
      expect(find.text('Your first estimate'), findsOneWidget);
      await next(tester, 'Open CycleCare');
      final periods = c
          .read(cycleTrackerControllerProvider)
          .requireValue
          .periods;
      expect(periods, hasLength(3), reason: 'nothing twice');
      expect(periods.first.endDate, isNotNull);
      expect(await c.read(lastHistoryImportProvider.future), isNotNull);
    });

    testWidgets('is not asked of someone following a pregnancy', (
      tester,
    ) async {
      seed();
      await pump(tester, const OnboardingScreen(), height: 1600);
      await tapOn(tester, way('goal-pregnancy'));
      await next(tester);
      expect(find.text('When is your due date?'), findsOneWidget);
      expect(way('onboarding-import'), findsNothing);
    });

    test('a start typed before the import is not recorded twice', () {
      final day = addCalendarDays(today, -9);
      final typed = const OnboardingAnswers().toggleStart(day);
      final both = typed.copyWith(recorded: {addCalendarDays(day, 1)});
      expect(both.startsNewestFirst, isEmpty);
      expect(both.allStartsNewestFirst, hasLength(1));
      // Taking the import back brings the typed one back.
      expect(both.copyWith(recorded: {}).startsNewestFirst, [day]);
    });
  });

  for (final (name, goal, extra, screen) in [
    (
      'conceive',
      TrackingGoal.tryingToConceive,
      <String, Object>{},
      const ModeDashboardScreen() as Widget,
    ),
    (
      'first periods',
      TrackingGoal.trackPeriods,
      firstOn,
      const ModeDashboardScreen(),
    ),
    ('onboarding', TrackingGoal.trackPeriods, firstOn, const OnboardingScreen()),
    ('settings', TrackingGoal.trackPeriods, firstOn, const SettingsScreen()),
  ]) {
    testWidgets('$name fits 320 px at 200% text', (tester) async {
      seed(goal: goal, periods: cycles, extra: extra);
      await pump(tester, screen, width: 320, scale: 2, height: 9000);
      expect(tester.takeException(), isNull);
      if (screen is OnboardingScreen) {
        await tapOn(tester, way('goal-firstPeriods'));
        await next(tester);
        expect(way('onboarding-import'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
