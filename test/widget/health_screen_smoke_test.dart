import 'package:cyclecare/features/health/application/health_controller.dart';
import 'package:cyclecare/features/health/health_screen.dart';
import 'package:cyclecare/features/health/presentation/bleeding_detail_sheet.dart';
import 'package:cyclecare/features/health/presentation/get_help_sheet.dart';
import 'package:cyclecare/features/health/presentation/premenstrual_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:flutter/material.dart';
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
      expect(find.text(name), findsOneWidget);
    }
    final container = _container(tester, HealthScreen);
    await _tap(tester, find.text('Heavy bleeding'));
    expect(find.text('When to see someone'), findsOneWidget);
    await _tap(
      tester,
      find.bySemanticsLabel(RegExp('This applies to me')).last,
    );
    expect(container.read(myConditionsProvider), ['heavy_bleeding']);
    expect(container.read(conditionSuggestionsProvider).bleedingDetail, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'cyclecare.health_conditions.v1',
      ),
      ['heavy_bleeding'],
    );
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
    await _tap(tester, find.text('Self checks'));
    expect(
      find.text('These questions cannot diagnose anything'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Premenstrual mood patterns'));
    expect(find.text('Please talk to someone now'), findsNothing);
    await _tap(tester, find.text('Yes').at(1));
    expect(find.text('Please talk to someone now'), findsOneWidget);

    // Five "yes" answers without the timing questions is not the pattern.
    for (final i in [0, 2, 3, 4]) {
      await _tap(tester, find.text('Yes').at(i));
    }
    for (final i in [5, 6]) {
      await _tap(tester, find.text('No').at(i));
    }
    expect(find.text('Not a close match'), findsOneWidget);
    for (final i in [5, 6]) {
      await _tap(tester, find.text('Yes').at(i));
    }
    expect(find.text('Worth raising with a doctor'), findsOneWidget);
    expect(find.textContaining('not a diagnosis'), findsOneWidget);
    await _finish(tester);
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
        for (final tab in ['Pain', 'Self checks']) {
          await tester.tap(find.text(tab));
          await settleShot(tester, frames: 6);
          expect(tester.takeException(), isNull, reason: tab);
        }
      }
      await _finish(tester);
    });
  }
}
