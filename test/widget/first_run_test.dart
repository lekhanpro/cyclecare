import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/onboarding/companion_choice.dart';
import 'package:cyclecare/features/onboarding/onboarding_answers.dart';
import 'package:cyclecare/features/onboarding/onboarding_finish.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_provider.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/settings/data_restore_screen.dart';
import 'package:cyclecare/features/tour/contextual_tips.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/calendar_finders.dart';
import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

const noReminders = (period: false, pill: false, checkIn: false);

void main() {
  late FakeNotificationGateway gateway;
  late ProviderContainer container;

  ProviderContainer open() {
    final opened = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(
          NotificationService(gateway: gateway),
        ),
      ],
    );
    addTearDown(opened.dispose);
    return opened;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    gateway = FakeNotificationGateway();
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = open();
    await container.read(cycleTrackerControllerProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light(const Color(0xff79516a)),
          routerConfig: container.read(appRouterProvider),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  group('landing', () {
    testWidgets('offers two equal ways in, and a restore', (tester) async {
      await pumpApp(tester);
      Size card(String title) =>
          tester.getSize(find.widgetWithText(PictureChoice, title));
      expect(card('Track my cycle'), card('I have a partner code'));
      await tapText(tester, 'Restore a backup');
      expect(find.byType(DataRestoreScreen), findsOneWidget);
    });

    testWidgets('a partner code never leads to questions about periods', (
      tester,
    ) async {
      await pumpApp(tester);
      await tapText(tester, 'I have a partner code');
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        AppRoutes.partnerDashboard,
      );
      expect(find.text('When did your last period start?'), findsNothing);
    });
  });

  testWidgets('every question can be skipped, and nothing is invented', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapText(tester, 'Track my cycle');
    var pages = 1;
    while (find.text('Open CycleCare').evaluate().isEmpty) {
      await tapText(tester, 'Skip');
      pages++;
      expect(pages, lessThan(20));
    }
    expect(pages, 8);
    expect(find.textContaining('your first estimate appears'), findsOneWidget);
    await tapText(tester, 'Open CycleCare');

    final router = container.read(appRouterProvider);
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.home);
    final tracker = container.read(cycleTrackerControllerProvider).requireValue;
    expect(tracker.preferences.onboardingCompleted, isTrue);
    expect(tracker.periods, isEmpty);
    expect(tracker.prediction, isNull);
    expect(container.read(companionEnabledProvider).requireValue, isFalse);
    expect(gateway.permissionRequests, 0, reason: 'nothing asked for one');
  });

  testWidgets('dates tapped on the calendar become the first estimate', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 1400));
    await tapText(tester, 'Track my cycle');
    await tapText(tester, 'Follow my cycle');
    await tapText(tester, 'Continue');
    expect(find.text('When did your last period start?'), findsOneWidget);
    // Two starts, both in last month so any test day works.
    await tester.tap(find.bySemanticsLabel(RegExp('^Previous month')));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    await tapCalendarDay(tester, DateTime(now.year, now.month - 1, 15));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Previous month')));
    await tester.pumpAndSettle();
    await tapCalendarDay(tester, DateTime(now.year, now.month - 2, 16));
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
    expect(find.textContaining('days apart'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tapText(tester, 'Skip');
    }
    await tapText(tester, 'No companion, thanks');
    await tapText(tester, 'Continue');
    await tapText(tester, 'Open CycleCare');

    final tracker = container.read(cycleTrackerControllerProvider).requireValue;
    expect(
      {for (final p in tracker.periods) calendarDay(p.startDate)},
      {
        DateTime(now.year, now.month - 1, 15),
        DateTime(now.year, now.month - 2, 16),
      },
    );
    expect(tracker.prediction, isNotNull);
    expect(
      tracker.selectedDate,
      calendarDay(now),
      reason: 'Log must open on today, not on an old period',
    );
  });

  testWidgets('a wheel answers only once it is turned or tapped', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 1200));
    await tapText(tester, 'Track my cycle');
    await tapText(tester, 'Follow my cycle');
    await tapText(tester, 'Continue');
    await tapText(tester, 'Skip');
    ValueWheel wheel(String name) =>
        tester.widget(find.byKey(ValueKey('wheel-$name')));
    ItemPill unsure(String name) =>
        tester.widget(find.byKey(ValueKey('unsure-$name')));

    // 28 is on the wheel, faint, and is not an answer yet.
    expect(wheel('cycle').value, isNull);
    expect(unsure('cycle').selected, isTrue);
    await tester.drag(
      find.byKey(const ValueKey('wheel-cycle')),
      const Offset(0, -96),
    );
    await tester.pumpAndSettle();
    expect(wheel('cycle').value, greaterThan(28));
    expect(unsure('cycle').selected, isFalse);
    expect(wheel('period').value, isNull);

    // The number in the middle can simply be tapped.
    await tester.tapAt(
      tester.getCenter(find.byKey(const ValueKey('wheel-period'))),
    );
    await tester.pumpAndSettle();
    expect(wheel('period').value, 5);
    await tester.tap(find.byKey(const ValueKey('unsure-period')));
    await tester.pumpAndSettle();
    expect(wheel('period').value, isNull);
    expect(wheel('cycle').value, isNotNull, reason: 'each its own answer');
  });

  testWidgets('a recent pregnancy asks when, on a calendar on the page', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 1400));
    await tapText(tester, 'Track my cycle');
    for (var i = 0; i < 4; i++) {
      await tapText(tester, 'Skip');
    }
    expect(find.text('Does any of this apply?'), findsOneWidget);
    expect(find.text('About when was that?'), findsNothing);
    await tapText(tester, 'A pregnancy ended');
    expect(find.text('About when was that?'), findsOneWidget);
    final today = DateTime.now();
    final day = DateTime(today.year, today.month - 1, 10);
    await tester.tap(find.bySemanticsLabel(RegExp('^Previous month')));
    await tester.pumpAndSettle();
    await tapCalendarDay(tester, day);
    await tester.pumpAndSettle();
    while (find.text('Open CycleCare').evaluate().isEmpty) {
      await tapText(tester, 'Continue');
    }
    await tapText(tester, 'Open CycleCare');
    final after = container.read(postpartumProvider).requireValue!;
    expect(after.birth, isFalse);
    expect(calendarDay(after.since), day);
  });

  testWidgets('a reminder asks the phone, and stays off when refused', (
    tester,
  ) async {
    gateway.enabled = false;
    await pumpApp(tester, size: const Size(390, 1200));
    await tapText(tester, 'Track my cycle');
    for (var i = 0; i < 5; i++) {
      await tapText(tester, 'Skip');
    }
    expect(find.text('Shall we remind you?'), findsOneWidget);
    expect(gateway.permissionRequests, 0);
    await tapText(tester, 'Before my period');
    expect(gateway.permissionRequests, 1);
    expect(find.text('Notifications are blocked'), findsOneWidget);
    await tapText(tester, 'Later');
    await tapText(tester, 'Continue');
    await tapText(tester, 'Skip');
    await tapText(tester, 'Open CycleCare');
    expect(
      container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .preferences
          .periodReminderEnabled,
      isFalse,
    );
  });

  testWidgets('back returns to the landing and keeps earlier answers', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapText(tester, 'Track my cycle');
    await tapText(tester, 'Follow a pregnancy');
    await tapText(tester, 'Continue');
    expect(find.text('When is your due date?'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('What is your goal?'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Track my cycle'), findsOneWidget);
  });

  for (final pregnant in [false, true]) {
    testWidgets(
      'fits a 320 px phone at 200% text (${pregnant ? 'pregnancy' : 'cycle'})',
      (tester) async {
        await pumpApp(tester, size: const Size(320, 640), textScale: 2);
        expect(tester.takeException(), isNull);
        await tapText(tester, 'Track my cycle');
        await tapText(
          tester,
          pregnant ? 'Follow a pregnancy' : 'Follow my cycle',
        );
        while (find.text('Open CycleCare').evaluate().isEmpty) {
          await tapText(tester, 'Continue');
          for (final answer in [
            'It varies a lot',
            'Implant',
            'I gave birth',
            'PMOS (also called PCOS)',
            'Rather not say',
          ]) {
            if (find.text(answer).evaluate().isNotEmpty) {
              await tapText(tester, answer);
              // A birth is not taken without a rough day.
              if (answer == 'I gave birth') {
                final day = calendarDayCell(calendarDay(DateTime.now()));
                await tester.ensureVisible(day);
                await tester.pumpAndSettle();
                await tapCalendarDay(
                  tester,
                  calendarDay(DateTime.now()),
                );
                await tester.pumpAndSettle();
              }
            }
          }
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  group('saving', () {
    test('a pregnancy with a due date is switched on properly', () async {
      final c = open();
      final due = addCalendarDays(DateTime.now(), 100);
      await finishOnboarding(
        c,
        OnboardingAnswers(goal: TrackingGoal.pregnancy, dueDate: due),
        reminders: noReminders,
        companion: null,
      );
      expect(c.read(pregnancyProvider).requireValue.isActive, isTrue);
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.pregnancy);
    });

    test('every answer that changes an estimate is stored', () async {
      final c = open();
      await finishOnboarding(
        c,
        OnboardingAnswers(
          method: BirthControlMethod.implant,
          recent: RecentPregnancy.ended,
          recentDate: DateTime(2026, 6, 1),
          pcos: true,
          perimenopause: true,
          predict: false,
          varies: true,
          birthYear: 1980,
          cycleLength: 40,
          periodLength: 6,
        ),
        reminders: noReminders,
        companion: null,
      );
      final fresh = open();
      await Future.wait([
        fresh.read(cycleTrackerControllerProvider.future),
        fresh.read(birthControlProvider.future),
        fresh.read(postpartumProvider.future),
      ]);
      final preferences = fresh
          .read(cycleTrackerControllerProvider)
          .requireValue
          .preferences;
      expect(preferences.goal, TrackingGoal.perimenopause);
      expect(preferences.averageCycleLength, 40);
      expect(preferences.averagePeriodLength, 6);
      expect(preferences.profileBirthYear, 1980);
      expect(
        fresh.read(birthControlProvider).requireValue.method,
        BirthControlMethod.implant,
      );
      expect(fresh.read(postpartumProvider).requireValue!.birth, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('cc.predict_periods'), isFalse);
      expect(
        prefs.getStringList('cyclecare.health_conditions.v1'),
        containsAll(['pcos', 'perimenopause']),
      );
    });

    test('running it twice adds nothing twice', () async {
      final c = open();
      final answers = OnboardingAnswers(
        periodStarts: {DateTime(2026, 10, 1), DateTime(2026, 10, 30)},
        pcos: true,
      );
      for (var i = 0; i < 2; i++) {
        await finishOnboarding(
          c,
          answers,
          reminders: noReminders,
          companion: null,
        );
      }
      expect(
        c.read(cycleTrackerControllerProvider).requireValue.periods,
        hasLength(2),
      );
      expect(
        (await SharedPreferences.getInstance()).getStringList(
          'cyclecare.health_conditions.v1',
        ),
        ['pcos'],
      );
    });

    test('the chosen companion is the one that arrives', () async {
      final c = open();
      await finishOnboarding(
        c,
        const OnboardingAnswers(),
        reminders: noReminders,
        companion: PetType.fox,
      );
      final fresh = open();
      final pet = await fresh.read(petProvider.future);
      expect((pet.type, pet.name), (PetType.fox, 'Pip'));
      expect(await fresh.read(companionEnabledProvider.future), isTrue);
    });

    test('a name someone chose survives a change of companion', () async {
      final c = open();
      await c.read(petProvider.future);
      await c.read(petProvider.notifier).setPetName('Biscuit');
      await saveCompanionChoice(c.read, PetType.cat);
      expect(c.read(petProvider).requireValue.name, 'Biscuit');
    });
  });

  testWidgets('someone already set up goes straight to Home, with no tips', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'cyclecare.preferences.v1': '{"onboardingCompleted":true}',
    });
    await pumpApp(tester);
    expect(
      container
          .read(appRouterProvider)
          .routeInformationProvider
          .value
          .uri
          .path,
      AppRoutes.home,
    );
    // Home builds the companion's card only when it is scrolled to, so nothing
    // may have asked for these yet. They load as time is pumped: waiting for a
    // provider's future here would stop the clock it needs.
    final companion = container.listen(companionEnabledProvider, (_, _) {});
    final tips = container.listen(contextualTipsProvider, (_, _) {});
    for (var i = 0; i < 20 && (!companion.read().hasValue || !tips.read().hasValue); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(companion.read().requireValue, isTrue);
    expect(tips.read().requireValue.on, isFalse);
  });
}
