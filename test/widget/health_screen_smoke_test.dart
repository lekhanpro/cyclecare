import 'package:cyclecare/core/platform/launch_routes.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/health/application/health_controller.dart';
import 'package:cyclecare/features/health/domain/breast_check.dart';
import 'package:cyclecare/features/health/domain/self_checks.dart';
import 'package:cyclecare/features/health/health_screen.dart';
import 'package:cyclecare/features/health/presentation/bleeding_detail_sheet.dart';
import 'package:cyclecare/features/health/presentation/breast_check_screen.dart';
import 'package:cyclecare/features/health/presentation/get_help_sheet.dart';
import 'package:cyclecare/features/health/presentation/premenstrual_screen.dart';
import 'package:cyclecare/features/health/presentation/self_check_screen.dart';
import 'package:cyclecare/features/reminders/domain/reminder.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shots/shot_harness.dart';

ProviderContainer _container(WidgetTester tester, Type screen) =>
    ProviderScope.containerOf(tester.element(find.byType(screen)));

Future<void> _finish(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settleShot(tester, frames: 6);
}

void main() {
  testWidgets('choosing a condition is saved and changes suggestions', (
    tester,
  ) async {
    await pumpShotScreen(tester, const HealthScreen(), height: 2400);
    for (final name in [
      'PMOS (formerly PCOS)',
      'Endometriosis',
      'PMDD',
      'Perimenopause',
      'Thyroid condition',
      'Heavy bleeding',
      'Absent periods',
    ]) {
      expect(find.widgetWithText(ItemPill, name), findsOneWidget);
    }
    final container = _container(tester, HealthScreen);
    // One tap on the pill, with nothing to open first.
    await _tap(tester, find.byKey(const ValueKey('condition-heavy_bleeding')));
    expect(container.read(myConditionsProvider), ['heavy_bleeding']);
    expect(container.read(conditionSuggestionsProvider).bleedingDetail, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'cyclecare.health_conditions.v1',
      ),
      ['heavy_bleeding'],
    );
    // Its page says when to see someone, and can take the choice back.
    await _tap(
      tester,
      find.byKey(const ValueKey('condition-card-heavy_bleeding')),
    );
    expect(find.text('When to see someone'), findsOneWidget);
    await _tap(
      tester,
      find.bySemanticsLabel(RegExp('This applies to me')).last,
    );
    expect(container.read(myConditionsProvider), isEmpty);
    await _finish(tester);
  });

  testWidgets('pain: log, advice for a 9, then what helped', (tester) async {
    await pumpShotScreen(
      tester,
      const HealthScreen(),
      prefs: ShotSeed.empty(),
      height: 2400,
    );
    await _tap(tester, find.text('Pain'));
    expect(find.text('No pain recorded'), findsOneWidget);
    await _tap(tester, find.text('Log pain'));
    await _tap(tester, find.bySemanticsLabel('Severity 9 of 10'));
    await _tap(tester, find.text('Lower back'));
    await _tap(tester, find.text('Heat'));
    await _tap(tester, find.text('Save entry'));

    final container = _container(tester, HealthScreen);
    final entry = container.read(painEntriesProvider).single;
    expect(entry.severity, 9);
    expect(entry.locations, ['Lower back']);
    expect(entry.relief.single.after, isNull);
    expect(find.text('Pain this strong should be checked'), findsOneWidget);
    await _tap(tester, find.text('Close'));
    expect(find.text('Pain this strong should be checked'), findsNothing);

    await _tap(tester, find.text('Rate what you tried'));
    await _tap(tester, find.bySemanticsLabel('Severity 4 of 10'));
    await _tap(tester, find.text('Done'));
    expect(
      find.textContaining('Heat: lower pain after 1 of 1 use'),
      findsOneWidget,
    );
    await _finish(tester);
  });

  testWidgets('self checks: hopelessness gets help at once, never a verdict', (
    tester,
  ) async {
    await pumpShotScreen(tester, const HealthScreen(), height: 3000);
    await _tap(tester, find.text('Checks'));
    for (final check in selfChecks) {
      expect(find.text(check.title), findsOneWidget);
    }
    final before = (await SharedPreferences.getInstance()).getKeys();
    final pmdd = selfChecks.last;
    await _tap(tester, find.text(pmdd.title));
    expect(find.textContaining('cannot diagnose anything'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('self-check-start')));

    final yes = find.byKey(const ValueKey('answer-true'));
    final no = find.byKey(const ValueKey('answer-false'));
    // One question at a time.
    expect(find.text(pmdd.questions[0]), findsOneWidget);
    expect(find.text(pmdd.questions[1]), findsNothing);
    await _tap(tester, yes);
    expect(find.text('Please talk to someone now'), findsNothing);
    await _tap(tester, yes);
    // It stays on this question, with somebody to talk to.
    expect(find.text(pmdd.questions[1]), findsOneWidget);
    expect(find.text('Please talk to someone now'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('self-check-next')));

    // Five "yes" answers without the timing questions is not the pattern.
    for (var i = 2; i < 5; i++) {
      await _tap(tester, yes);
    }
    await _tap(tester, no);
    await _tap(tester, no);
    expect(find.text('Not a close match'), findsOneWidget);
    expect(find.text('Please talk to someone now'), findsOneWidget);

    // The phone's Back walks back through the questions.
    for (var i = 0; i < 2; i++) {
      await tester.binding.handlePopRoute();
      await settleShot(tester, frames: 6);
    }
    expect(find.text(pmdd.questions[5]), findsOneWidget);
    await _tap(tester, yes);
    await _tap(tester, yes);
    expect(find.text('Worth raising with a doctor'), findsOneWidget);
    expect(find.textContaining('not a diagnosis'), findsOneWidget);

    // Nothing was written, and it starts blank the next time.
    expect((await SharedPreferences.getInstance()).getKeys(), before);
    await _tap(tester, find.byKey(const ValueKey('self-check-done')));
    await _tap(tester, find.text(pmdd.title));
    await _tap(tester, find.byKey(const ValueKey('self-check-start')));
    expect(find.byKey(const ValueKey('self-check-next')), findsNothing);
    await _finish(tester);
  });

  testWidgets('breast and chest check: three steps, and never "all is well"', (
    tester,
  ) async {
    await pumpShotApp(tester, route: AppRoutes.breastCheck, height: 1600);
    expect(find.textContaining('about once a month'), findsOneWidget);
    for (final sign in breastCheckSigns) {
      expect(find.text(sign), findsOneWidget);
    }
    await _tap(tester, find.byKey(const ValueKey('breast-check-start')));
    final next = find.byKey(const ValueKey('breast-check-next'));
    for (final step in BreastCheckStep.values) {
      expect(find.text(step.title), findsOneWidget);
      if (step != BreastCheckStep.nipples) await _tap(tester, next);
    }
    await _tap(tester, find.byKey(const ValueKey('breast-check-nothing')));
    expect(find.textContaining('cannot rule anything out'), findsOneWidget);
    for (final word in ['healthy', 'normal', 'all clear', 'nothing to worry']) {
      expect(
        find.textContaining(RegExp(word, caseSensitive: false)),
        findsNothing,
      );
    }
    await _tap(tester, find.byKey(const ValueKey('breast-check-back')));
    await _tap(tester, find.byKey(const ValueKey('breast-check-changed')));
    expect(find.text('See a doctor'), findsOneWidget);
    expect(find.text(breastCheckSeeDoctor), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('medicines have a way in before there is one', (tester) async {
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      prefs: ShotSeed.empty(),
      height: 5000,
    );
    // Further along the row than it is wide.
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('tool-medicines')),
      find.byKey(const ValueKey('tool-partner')),
      const Offset(-120, 0),
    );
    await _tap(tester, find.byKey(const ValueKey('tool-medicines')));
    expect(find.text('What do you take?'), findsOneWidget);
    await _finish(tester);

    await pumpShotApp(
      tester,
      route: AppRoutes.pet,
      prefs: ShotSeed.empty(),
      height: 5000,
    );
    await _tap(tester, find.byKey(const ValueKey('care-medicines')));
    expect(find.text('What do you take?'), findsOneWidget);
    await _finish(tester);
  });

  test('its reminder opens it', () {
    expect(
      parseLaunchRouteString(
        NotificationService.launchUriForType(ReminderType.breastCheckReminder),
      ),
      AppRoutes.breastCheck,
    );
  });

  testWidgets('bleeding detail keeps the rest of the day and gives advice', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showBleedingDetailSheet(context),
            child: const Text('Open'),
          ),
        ),
      ),
      height: 2400,
    );
    final container = _container(tester, Scaffold);
    await container.read(cycleTrackerControllerProvider.future);
    await _tap(tester, find.text('Open'));
    await _tap(tester, find.text('Two or more an hour'));
    await _tap(tester, find.byTooltip('More: Pads'));
    await _tap(tester, find.text('Save'));
    final log = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .logFor(ShotSeed.today)!;
    expect(log.changeRate, 'Two or more an hour');
    expect(log.padCount, 1);
    expect(log.tamponCount, isNull);
    expect(log.moods, ['Calm']);
    expect(find.text('Very heavy bleeding can need help'), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('premenstrual check-in saves only what was rated', (
    tester,
  ) async {
    await pumpShotScreen(tester, const PremenstrualScreen(), height: 2400);
    expect(find.text('If things feel too much'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('3, A lot').first);
    await _tap(tester, find.text('Save check-in'));
    final raw = (await SharedPreferences.getInstance()).getString(
      'cc.health.premenstrual.v1',
    );
    expect(raw, contains('"low":3'));
    expect(raw, isNot(contains('sleep')));
    await _finish(tester);
  });

  testWidgets('import: preview, add, undo', (tester) async {
    await pumpShotScreen(
      tester,
      const PeriodImportScreen(),
      prefs: ShotSeed.empty(),
      height: 2000,
      overrides: [
        csvTextPickerProvider.overrideWithValue(
          () async =>
              'start date,end date\n2024-01-03,2024-01-07\n2024-02-01,\n',
        ),
      ],
    );
    final container = _container(tester, PeriodImportScreen);
    List<CycleEvent> periods() =>
        container.read(cycleTrackerControllerProvider).requireValue.periods;
    await _tap(tester, find.byKey(const ValueKey('import-choose')));
    expect(find.text('To add'), findsOneWidget);
    expect(periods(), isEmpty);
    await _tap(tester, find.byKey(const ValueKey('import-add')));
    expect(periods(), hasLength(2));
    expect(periods().last.endDate, DateTime(2024, 1, 7));
    await _tap(tester, find.byKey(const ValueKey('import-undo')));
    await _tap(tester, find.text('Undo import').last);
    expect(periods(), isEmpty);
    await _finish(tester);
  });

  for (final (name, screen) in <(String, Widget)>[
    ('health hub', const HealthScreen()),
    ('conditions', const ConditionsScreen()),
    for (final check in selfChecks)
      ('self check ${check.id}', SelfCheckScreen(check: check)),
    ('breast check', const BreastCheckScreen()),
    ('check-in', const PremenstrualScreen()),
    (
      'help sheet',
      const Scaffold(body: SingleChildScrollView(child: GetHelpContent())),
    ),
    ('import', const PeriodImportScreen()),
  ]) {
    testWidgets('$name fits 320 wide at 200 percent', (tester) async {
      await pumpShotScreen(
        tester,
        screen,
        width: 320,
        height: 1400,
        textScale: 2,
        dark: true,
      );
      if (screen is HealthScreen) {
        for (final tab in ['Pain', 'Checks']) {
          await tester.tap(find.text(tab));
          await settleShot(tester, frames: 6);
          expect(tester.takeException(), isNull, reason: tab);
        }
      }
      if (screen is SelfCheckScreen) {
        await _tap(tester, find.byKey(const ValueKey('self-check-start')));
        for (var i = 0; i < screen.check.questions.length; i++) {
          await _tap(tester, find.byKey(const ValueKey('answer-true')));
          final next = find.byKey(const ValueKey('self-check-next'));
          if (i == screen.check.supportQuestion) await _tap(tester, next);
        }
        expect(find.text('Worth raising with a doctor'), findsOneWidget);
      }
      if (screen is BreastCheckScreen) {
        await _tap(tester, find.byKey(const ValueKey('breast-check-start')));
        for (var i = 0; i < 2; i++) {
          await _tap(tester, find.byKey(const ValueKey('breast-check-next')));
        }
        await _tap(tester, find.byKey(const ValueKey('breast-check-changed')));
      }
      await _finish(tester);
    });
  }

  // Last: the real letters stay loaded for the rest of the file.
  testWidgets('the tabs of Health keep each word on one line', (tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotScreen(
      tester,
      const HealthScreen(),
      width: 320,
      height: 1400,
      textScale: 2,
    );
    for (final tab in ['Overview', 'Pain', 'Checks']) {
      final words = find.descendant(
        of: find.byType(SegmentedTabs<HealthTab>),
        matching: find.text(tab),
      );
      final paragraph = tester.renderObject<RenderParagraph>(words);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: tab.length),
      );
      expect({for (final box in boxes) box.top}, hasLength(1), reason: tab);
    }
    await _finish(tester);
  });
}
