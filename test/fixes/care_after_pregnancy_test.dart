// Faults around birth, loss and a second pregnancy, each found in 3.3.

import 'dart:convert';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/onboarding/onboarding_answers.dart';
import 'package:cyclecare/features/onboarding/onboarding_finish.dart';
import 'package:cyclecare/features/pregnancy/application/contraction_controller.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/pregnancy/domain/contraction.dart';
import 'package:cyclecare/features/pregnancy/domain/help_guidance.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/pregnancy/presentation/contraction_timer_screen.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/self_care/domain/gentle_positions.dart';
import 'package:cyclecare/features/self_care/presentation/movement_screen.dart';
import 'package:cyclecare/features/settings/settings_screen.dart';
import 'package:cyclecare/features/stages/application/after_birth_controller.dart';
import 'package:cyclecare/features/stages/application/antenatal_controller.dart';
import 'package:cyclecare/features/stages/domain/antenatal_schedules.dart';
import 'package:cyclecare/features/together/presentation/warmth_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/presentation/home_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';
import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';

void main() {
  final today = ShotSeed.today;
  DateTime ago(int days) => addCalendarDays(today, -days);
  Finder key(String value) => find.byKey(ValueKey(value));

  Map<String, Object> ended(int days, {required bool birth}) => {
    'cc.life.postpartum_since': ago(days).toIso8601String(),
    'cc.life.postpartum_birth': birth,
  };
  Map<String, Object> pregnant(int week) => {
    'cc.preg.active': true,
    'cc.preg.dueDate': addCalendarDays(today, 280 - week * 7).toIso8601String(),
  };

  late TestWorld world;
  setUp(() => world = TestWorld(today.add(const Duration(hours: 10))));

  Future<ProviderContainer> open() async {
    final c = world.container();
    c.listen(pregnancyProvider, (_, __) {});
    c.listen(afterBirthToolsProvider, (_, __) {});
    await c.read(cycleTrackerControllerProvider.future);
    await c.read(pregnancyProvider.future);
    await c.read(postpartumProvider.future);
    await c.read(postpartumRecordsProvider.future);
    return c;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
  }

  group('"I gave birth" in setup', () {
    test('opens the after-birth tools', () async {
      seed();
      final c = await open();
      await finishOnboarding(
        c,
        OnboardingAnswers(recent: RecentPregnancy.birth, recentDate: ago(12)),
        reminders: (period: false, pill: false, checkIn: false),
        companion: null,
      );
      expect(c.read(postpartumRecordsProvider).requireValue.birth, ago(12));
      expect(c.read(afterBirthToolsProvider), isTrue);
    });

    test('answered in an older version, opens them too and stays', () async {
      seed(extra: ended(12, birth: true));
      final c = await open();
      expect(c.read(afterBirthToolsProvider), isTrue);
      // Kept, even once estimates were resumed.
      await c.read(postpartumProvider.notifier).end();
      expect((await open()).read(afterBirthToolsProvider), isTrue);
    });

    test('a loss never becomes a birth', () async {
      seed(extra: ended(12, birth: false));
      final c = await open();
      expect(c.read(postpartumRecordsProvider).requireValue.birth, isNull);
      expect(c.read(afterBirthToolsProvider), isFalse);
    });
  });

  group('support after a loss', () {
    testWidgets('is one tap from Today, only for that time', (tester) async {
      Future<void> home(String state) async {
        await tester.runAsync(loadShotFonts);
        await pumpShotApp(
          tester,
          route: AppRoutes.home,
          prefs: homeStates().firstWhere((s) => s.$1 == state).$2,
          height: 2600,
        );
      }

      for (final other in ['luteal', 'postpartum']) {
        await home(other);
        expect(key('home-support'), findsNothing, reason: other);
        await close(tester);
      }
      await home('after-loss');
      await tester.tap(key('home-support'));
      await settleShot(tester);
      expect(find.text(EndedPregnancyCopy.title), findsOneWidget);
      expect(find.text('Miscarriage UK'), findsOneWidget);
      await close(tester);
    });

    testWidgets('is shown once when tracking is stopped on Today', (
      tester,
    ) async {
      await tester.runAsync(loadShotFonts);
      await pumpShotApp(
        tester,
        route: AppRoutes.home,
        prefs: homeStates().firstWhere((s) => s.$1 == 'pregnant').$2,
        height: 12000,
      );
      await tester.tap(key('stop-pregnancy'));
      await settleShot(tester);
      await tester.tap(key('ending-ended'));
      await settleShot(tester);
      await tester.tap(find.text('Continue'));
      await settleShot(tester);
      await settleShot(tester);
      expect(find.text(EndedPregnancyCopy.title), findsOneWidget);
      await tester.pageBack();
      await settleShot(tester);
      expect(find.text(EndedPregnancyCopy.title), findsNothing);
      expect(key('home-support'), findsOneWidget);
      await close(tester);
    });

    for (final (name, extra, title) in [
      ('nothing recorded', <String, Object>{}, 'Pregnancy'),
      ('a birth', ended(20, birth: true), 'After birth'),
      ('a loss', ended(20, birth: false), 'Support'),
    ]) {
      testWidgets('the settings row after $name is "$title"', (tester) async {
        seed(extra: extra);
        await pumpScreen(
          tester,
          await open(),
          const SettingsScreen(),
          size: const Size(420, 3200),
        );
        for (final row in ['Pregnancy', 'After birth', 'Support']) {
          expect(
            find.text(row),
            row == title ? findsOneWidget : findsNothing,
            reason: row,
          );
        }
        await tapOn(tester, find.text(title));
        expect(find.text('Page /pregnancy'), findsOneWidget);
      });
    }
  });

  group('no period recorded', () {
    HomeStatus status({bool postpartum = false, bool predict = true}) =>
        HomeStatus.of(
          CycleTrackerState(
            periods: const [],
            logs: const [],
            preferences: const CyclePreferences(),
            prediction: null,
            selectedDate: today,
            today: today,
          ),
          resolveEstimatePolicy(
            goal: TrackingGoal.trackPeriods,
            pregnancyActive: false,
            postpartum: postpartum,
            hormonalContraception: false,
            predictPeriods: predict,
          ),
        );

    test('after a pregnancy, asks for no date and promises nothing', () {
      final paused = status(postpartum: true);
      expect(paused.big, 'No estimates for now');
      expect(paused.detail, 'Estimates are paused until your periods return.');
    });

    test('promises an estimate only when there will be one', () {
      expect(status().detail, contains('first estimate'));
      expect(status(predict: false).detail, isNot(contains('first estimate')));
    });
  });

  group('once a period is recorded', () {
    testWidgets('the after-birth page says estimates are back', (tester) async {
      for (final (periods, paused) in [
        (<CycleEvent>[], true),
        ([period(ago(3))], false),
      ]) {
        seed(periods: periods, extra: ended(90, birth: true));
        await pumpScreen(tester, await open(), const PregnancyScreen());
        expect(
          find.textContaining('stay off until your periods return'),
          paused ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('estimates are on again'),
          paused ? findsNothing : findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('Settings stops offering to resume', (tester) async {
      for (final birth in [true, false]) {
        for (final back in [false, true]) {
          seed(
            periods: [if (back) period(ago(3))],
            extra: ended(60, birth: birth),
          );
          await pumpScreen(
            tester,
            await open(),
            const SettingsScreen(),
            size: const Size(420, 3200),
          );
          expect(
            find.text('Estimates are paused'),
            back ? findsNothing : findsOneWidget,
          );
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });

  testWidgets('gentle movement is offered nowhere in pregnancy or after', (
    tester,
  ) async {
    for (final (extra, offered) in [
      (<String, Object>{}, true),
      (pregnant(20), false),
      (ended(20, birth: true), false),
      (ended(20, birth: false), false),
    ]) {
      for (final screen in const [
        RelaxScreen(),
        WarmthScreen(),
        // However it is opened.
        MovementScreen(),
      ]) {
        seed(extra: extra);
        await pumpScreen(
          tester,
          await open(),
          screen,
          size: const Size(390, 3200),
        );
        expect(
          find.textContaining(
            RegExp(
              'gentle movement|${GentlePosition.childsPose.title}',
              caseSensitive: false,
            ),
          ),
          offered ? findsWidgets : findsNothing,
          reason: '$screen, $extra',
        );
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  group('a second pregnancy', () {
    test('starts with nothing ticked on the same schedule', () async {
      seed(extra: pregnant(20));
      final c = await open();
      final ticks = c.read(antenatalChoicesProvider.notifier);
      await ticks.setRegion(AntenatalRegion.values.first);
      await ticks.toggle('uk.booking');
      final notifier = c.read(pregnancyProvider.notifier);
      // New dates are not a new pregnancy.
      await notifier.activate(addCalendarDays(today, 120));
      expect(
        c.read(antenatalChoicesProvider).requireValue.isDone('uk.booking'),
        isTrue,
      );
      await notifier.endWithoutBirth(today);
      await notifier.activate(addCalendarDays(today, 250));
      final after = c.read(antenatalChoicesProvider).requireValue;
      expect(after.done, isEmpty);
      expect(after.region, AntenatalRegion.values.first);
    });

    testWidgets('has timings of its own, and the old ones can be read', (
      tester,
    ) async {
      final old = ago(400).add(const Duration(hours: 3));
      seed(
        extra: {
          ...pregnant(37),
          ContractionController.storageKey: jsonEncode({
            'version': 1,
            'contractions': [
              // Never stopped: it must not keep the button busy now.
              Contraction(
                id: 'open',
                start: old.add(const Duration(minutes: 6)),
              ).toJson(),
              Contraction(
                id: 'old',
                start: old,
                end: old.add(const Duration(seconds: 50)),
              ).toJson(),
            ],
          }),
        },
      );
      final c = await open();
      await pumpScreen(
        tester,
        c,
        const ContractionTimerScreen(),
        size: const Size(390, 2400),
      );
      expect(find.text('Recorded'), findsNothing);
      expect(find.textContaining('Last one'), findsNothing);
      expect(find.text('Start'), findsOneWidget);

      await tapOn(tester, key('contraction-toggle'));
      expect(find.text('Stop'), findsOneWidget);
      await tapOn(tester, key('contraction-toggle'));
      expect(find.text('Recorded'), findsOneWidget);
      expect(find.byTooltip('Delete this timing'), findsOneWidget);

      // Clearing is about this pregnancy only.
      await tester.tap(find.byTooltip('Clear all timings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear timings'));
      await tester.pumpAndSettle();
      expect(find.text('Recorded'), findsNothing);

      await tapOn(tester, key('earlier-timings'));
      expect(find.byTooltip('Delete this timing'), findsNWidgets(2));
      expect(find.textContaining('Lasted 50 s'), findsOneWidget);
      expect(find.textContaining('End not recorded'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('weight on the pregnancy page is in the chosen unit', (
    tester,
  ) async {
    seed(
      logs: [
        DailyLog(date: ago(30), weightKg: 60),
        DailyLog(date: ago(1), weightKg: 62),
      ],
      extra: {...pregnant(20), 'cc.unit.weight': 'pounds'},
    );
    await pumpScreen(
      tester,
      await open(),
      const PregnancyScreen(),
      size: const Size(390, 6000),
    );
    expect(find.textContaining('136.7 lb'), findsOneWidget);
    expect(find.textContaining('first 132.3 lb'), findsOneWidget);
    expect(find.textContaining(' kg'), findsNothing);
  });

  testWidgets('Care has no short courses after a loss', (tester) async {
    await tester.runAsync(loadShotFonts);
    for (final (state, shown) in [('luteal', true), ('after-loss', false)]) {
      await pumpShotApp(
        tester,
        route: '/pet',
        prefs: homeStates().firstWhere((s) => s.$1 == state).$2,
        height: 3600,
        width: 1400,
      );
      expect(key('care-relax'), findsOneWidget);
      expect(key('care-courses'), shown ? findsOneWidget : findsNothing);
      await close(tester);
    }
  });
}
