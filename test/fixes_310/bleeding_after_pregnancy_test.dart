// Bleeding from a file, or read from the phone, does not say periods are back
// after a birth or loss. Only the person does. And a birth date is asked for,
// never made up.

import 'dart:convert';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/health_connect/domain/phone_days.dart';
import 'package:cyclecare/features/health_connect/domain/phone_merge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/onboarding/onboarding_answers.dart';
import 'package:cyclecare/features/onboarding/onboarding_finish.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/stages/application/after_birth_controller.dart';
import 'package:cyclecare/features/tracking/application/cycle_review_providers.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/history_importer.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_deviations.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/history_import.dart';
import 'package:cyclecare/features/tracking/domain/history_import_plan.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/pregnancy/fakes.dart' show TestWorld;
import '../support/calendar_finders.dart';
import 'support.dart';

final _today = ShotSeed.today;

String _csv(List<int> starts) => [
  'start date,end date',
  for (final start in starts)
    '${_iso(ago(start))},${_iso(ago(start > 4 ? start - 4 : 0))}',
].join('\n');

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

Future<HistoryPlan> _plan(ProviderContainer c, List<int> starts) async {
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

void main() {
  for (final birth in [false, true]) {
    test('from a file after a ${birth ? 'birth' : 'loss'}: estimates wait, '
        'after a restart too, and undo leaves nothing', () async {
      SharedPreferences.setMockInitialValues(ended(birth: birth));
      final c = TestWorld(_today).container();
      final importer = c.read(historyImporterProvider);
      final record = await importer.run(
        await _plan(c, [90, 8]),
        useTheirs: false,
      );
      expect(records(c).periods, hasLength(2), reason: 'nothing is lost');
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
      expect(
        c.read(deviationSuppressionProvider),
        DeviationSuppression.postpartum,
      );

      final fresh = TestWorld(_today).container();
      await fresh.read(cycleTrackerControllerProvider.future);
      await fresh.read(postpartumProvider.future);
      expect(
        fresh.read(estimatePolicyProvider).pause,
        EstimatePause.postpartum,
      );
      // One the person records does say so.
      await fresh
          .read(cycleTrackerControllerProvider.notifier)
          .upsertPeriod(startDate: ago(1), endDate: null);
      expect(fresh.read(estimatePolicyProvider).pause, EstimatePause.none);

      await importer.undo(record);
      expect(c.read(postpartumProvider).requireValue!.notReturns, isEmpty);
    });
  }

  test('saying it is a period names the bleeding from the file too, until '
      'that is undone', () async {
    for (final (day, joins) in [(1, true), (3, false)]) {
      SharedPreferences.setMockInitialValues(ended(birth: false, days: 20));
      final c = TestWorld(_today).container();
      // From six days ago to two days ago.
      await c
          .read(historyImporterProvider)
          .run(await _plan(c, [90, 6]), useTheirs: false);
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
      final tracker = c.read(cycleTrackerControllerProvider.notifier);
      final change = await tracker.startPeriod(ago(day));
      expect(change.changed, joins);
      expect(records(c).periods, hasLength(2));
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.none);
      if (joins) {
        await tracker.undoPeriodChange(change);
        expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
      }
    }
  });

  testWidgets('the page after a birth does not call it the first period', (
    tester,
  ) async {
    await openApp(tester, AppRoutes.pregnancy, {
      ...ShotSeed.encode(
        periods: [
          CycleEvent(id: 'file', startDate: ago(6), endDate: ago(2)),
        ],
        logs: const [],
        preferences: const CyclePreferences(onboardingCompleted: true),
      ),
      ...ended(birth: true, days: 60),
      'cc.life.postpartum_not_returns.v1': ['file'],
    });
    expect(find.textContaining('may be your first one'), findsOneWidget);
    expect(find.textContaining('Recorded on'), findsNothing);
    await closeApp(tester);
  });

  test('a file that moves a recorded period past the loss is no yes either', () async {
    SharedPreferences.setMockInitialValues({
      ...ShotSeed.encode(
        periods: [
          CycleEvent(id: 'mine', startDate: ago(10), endDate: ago(7)),
        ],
        logs: const [],
        preferences: const CyclePreferences(onboardingCompleted: true),
      ),
      ...ended(birth: false),
    });
    final c = TestWorld(_today).container();
    await c
        .read(historyImporterProvider)
        .run(await _plan(c, [8]), useTheirs: true);
    expect(records(c).periods.single.startDate, ago(8));
    expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
  });

  test('the answer is in a backup', () {
    expect(
      storageRegistry
          .singleWhere((k) => k.key == 'cc.life.postpartum_not_returns.v1')
          .kind,
      StorageKind.backup,
    );
  });

  testWidgets('the import asks before it adds, and takes a yes', (
    tester,
  ) async {
    for (final yes in [false, true]) {
      final c = await openApp(
        tester,
        AppRoutes.settings,
        {...ShotSeed.empty(), ...ended(birth: false)},
        overrides: [
          csvTextPickerProvider.overrideWithValue(() async => _csv([90, 8])),
        ],
        height: 6000,
      );
      await tapOn(tester, find.text('Bring your history'));
      await tapOn(tester, key('import-choose'));
      expect(find.text('Was this a period?'), findsOneWidget);
      expect(find.textContaining('after your pregnancy ended'), findsOne);
      if (yes) await tapOn(tester, find.text('Yes'));
      await tapOn(tester, key('import-add'));
      expect(records(c).periods, hasLength(2));
      expect(
        c.read(estimatePolicyProvider).pause,
        yes ? EstimatePause.none : EstimatePause.postpartum,
      );
      await closeApp(tester);
    }
  });

  testWidgets('nothing is asked without a birth or loss, or about bleeding '
      'before it', (tester) async {
    for (final (prefs, starts) in [
      (<String, Object>{}, [90, 8]),
      (ended(birth: false), [90, 40]),
    ]) {
      await openApp(
        tester,
        AppRoutes.settings,
        {...ShotSeed.empty(), ...prefs},
        overrides: [
          csvTextPickerProvider.overrideWithValue(() async => _csv(starts)),
        ],
      );
      await tapOn(tester, find.text('Bring your history'));
      await tapOn(tester, key('import-choose'));
      expect(key('import-found'), findsOneWidget);
      expect(key('periods-returned'), findsNothing);
      await closeApp(tester);
    }
  });

  test('bleeding read from the phone after a loss stays a log', () {
    int at(DateTime day) => day.millisecondsSinceEpoch;
    final merge = mergePhoneDays(
      PhoneDays.of([
        PhoneRecord(
          id: 'p',
          kind: PhoneKind.period,
          start: at(ago(8)),
          end: at(ago(4)),
          package: 'com.example.other',
          app: 'Other tracker',
        ),
      ], today: _today),
      logs: const [],
      periods: const [],
      marks: const {},
      today: _today,
      readsPeriods: false,
    );
    expect(merge.periods, isEmpty);
  });

  test('a birth without a day saves no birth date; with one it opens the '
      'after-birth tools', () async {
    const none = (period: false, pill: false, checkIn: false);
    for (final day in [null, ago(20)]) {
      SharedPreferences.setMockInitialValues({});
      final c = TestWorld(_today).container();
      await finishOnboarding(
        c,
        OnboardingAnswers(recent: RecentPregnancy.birth, recentDate: day),
        reminders: none,
        companion: null,
      );
      expect((await c.read(postpartumRecordsProvider.future)).birth, day);
      expect(c.read(estimatePolicyProvider).pause, EstimatePause.postpartum);
      expect(c.read(afterBirthToolsProvider), day != null);
    }
  });

  testWidgets('first run does not go on from a birth without a rough day', (
    tester,
  ) async {
    final c = await openApp(tester, AppRoutes.onboarding, {}, height: 2400);
    Future<void> go() => tapOn(tester, find.text('Continue'));
    await tapOn(tester, key('goal-trackPeriods'));
    for (var i = 0; i < 4; i++) {
      await go();
    }
    expect(find.text('Does any of this apply?'), findsOneWidget);
    await tapOn(tester, find.text('I gave birth'));
    await go();
    expect(find.text('Does any of this apply?').hitTestable(), findsOneWidget);
    final semantics = tester.ensureSemantics();
    await tapOn(
      tester,
      find.bySemanticsLabel(RegExp('^Previous month')).hitTestable(),
    );
    semantics.dispose();
    final day = DateTime(_today.year, _today.month - 1, 1);
    await tapCalendarDay(tester, day);
    await settleShot(tester);
    while (find.text('Open CycleCare').evaluate().isEmpty) {
      await go();
    }
    await tapOn(tester, find.text('Open CycleCare'));
    expect(c.read(postpartumProvider).requireValue!.since, day);
    expect(c.read(postpartumRecordsProvider).requireValue.birth, day);
    await closeApp(tester);
  });
}
