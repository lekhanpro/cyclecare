import 'dart:convert';

import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 10, 3, 9);
  final lastStart = DateTime(2026, 10, 1);
  final periods = [
    for (var i = 0; i < 6; i++)
      CycleEvent(
        id: 'p$i',
        startDate: lastStart.subtract(Duration(days: 28 * i)),
        endDate: lastStart.subtract(Duration(days: 28 * i - 4)),
      ),
  ];
  final prediction = const CyclePredictionService().buildPrediction(
    periods: periods,
    preferences: const CyclePreferences(averageCycleLength: 28),
    referenceDate: now,
  )!;

  test('revising keeps a pause and a hold, and dates new consent', () async {
    SharedPreferences.setMockInitialValues({
      PartnerShareSettingsController.storageKey: PartnerShareSettings(
        categories: const {PartnerCategory.phase, PartnerCategory.mood},
        paused: true,
        stageHeld: true,
        consentedStage: 'pregnancy',
        consentedAt: DateTime(2020),
      ).encode(),
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final before = await container.read(partnerShareSettingsProvider.future);
    final notifier = container.read(partnerShareSettingsProvider.notifier);
    PartnerShareSettings read() =>
        container.read(partnerShareSettingsProvider).requireValue;

    await notifier.revise(before.copyWith(categories: {PartnerCategory.phase}));
    expect(read().categories, {PartnerCategory.phase});
    expect(read().consentedAt, DateTime(2020), reason: 'less is not new consent');
    await notifier.revise(
      before.copyWith(
        categories: {PartnerCategory.phase, PartnerCategory.pain},
        paused: false,
      ),
    );
    expect(read().consentedAt!.year, greaterThan(2020));
    expect(read().paused, isTrue);
    expect(read().stageHeld, isTrue);
    expect(read().consentedStage, 'pregnancy');
  });

  test('nothing can be revised before somebody agreed', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(partnerShareSettingsProvider.future);
    await container
        .read(partnerShareSettingsProvider.notifier)
        .revise(const PartnerShareSettings(categories: {PartnerCategory.mood}));
    final after = container.read(partnerShareSettingsProvider).requireValue;
    expect(after.categories, isEmpty);
    expect(after.isSetUp, isFalse);
  });

  group('consent defaults', () {
    test('stored defaults share nothing', () {
      const s = PartnerShareSettings();
      expect(s.isSetUp, isFalse);
      expect(s.isSharing, isFalse);
      expect(s.effectiveCategories, isEmpty);
    });

    test('chosen categories are inert until consent is recorded', () {
      const s = PartnerShareSettings(
        categories: {PartnerCategory.phase, PartnerCategory.mood},
      );
      expect(s.effectiveCategories, isEmpty);
      final options = PartnerSharingOptions.fromSettings(s);
      expect(options.sharePhase, isFalse);
      expect(options.shareMood, isFalse);
    });

    test('setup suggests only phase, period estimate and tips', () {
      expect(PartnerShareSettings.suggestedCategories, {
        PartnerCategory.phase,
        PartnerCategory.periodEstimate,
        PartnerCategory.tips,
      });
      for (final sensitive in [
        PartnerCategory.fertileWindow,
        PartnerCategory.ovulation,
        PartnerCategory.mood,
        PartnerCategory.symptoms,
        PartnerCategory.pain,
      ]) {
        expect(PartnerShareSettings.suggestedCategories, isNot(contains(sensitive)));
      }
    });

    test('pausing stops every field', () {
      final s = PartnerShareSettings(
        categories: PartnerCategory.values.toSet(),
        consentedAt: now,
        paused: true,
      );
      expect(s.isSharing, isFalse);
      final snap = buildPartnerSnapshot(
        prediction: prediction,
        todayLog: DailyLog(date: now, mood: 'Calm', painLevel: 3),
        options: PartnerSharingOptions.fromSettings(s),
        ownerName: '',
        now: now,
        periods: periods,
        historyWindow: s.historyWindow,
      );
      expect(snap.toJson().keys.toSet(), {'c', 'x', 'd'});
    });
  });

  group('private fields never leave', () {
    test('no category exists for intimacy, tests or daily notes', () {
      final wires = PartnerCategory.values.map((c) => c.wire).toSet();
      for (final private in [
        'intimacy',
        'protection',
        'libido',
        'pregnancy_test',
        'ovulation_test',
        'test_note',
        'notes',
        'temperature',
      ]) {
        expect(wires, isNot(contains(private)));
        expect(PartnerCategory.fromWire(private), isNull);
      }
    });

    test('everything switched on still sends no private log value', () {
      final s = PartnerShareSettings(
        categories: PartnerCategory.values.toSet(),
        consentedAt: now,
        note: 'Hello',
        historyWindow: PartnerHistoryWindow.threeCycles,
      );
      final log = DailyLog.fromJson({
        'date': now.toIso8601String(),
        'mood': 'Calm',
        'notes': 'SECRET-NOTE',
        'testNote': 'SECRET-TEST',
        'intimacy': 'partnered',
        'pregnancyTest': 'positive',
      });
      final snap = buildPartnerSnapshot(
        prediction: prediction,
        todayLog: log,
        options: PartnerSharingOptions.fromSettings(s),
        ownerName: 'Ava',
        now: now,
        periods: periods,
        historyWindow: s.historyWindow,
      );
      final wire = jsonEncode(snap.toJson());
      expect(wire, isNot(contains('SECRET')));
      expect(wire, isNot(contains('partnered')));
      expect(wire, isNot(contains('positive')));
      expect(snap.note, 'Hello');
    });
  });

  group('history window', () {
    test('today only shares no past periods', () {
      expect(
        sharedPeriodsWithin(periods, PartnerHistoryWindow.todayOnly, now),
        isEmpty,
      );
    });

    test('one cycle shares about two months, newest first', () {
      final shared =
          sharedPeriodsWithin(periods, PartnerHistoryWindow.oneCycle, now);
      expect(shared.first.start, DateTime(2026, 10, 1));
      for (final p in shared) {
        expect(
          p.start.isBefore(now.subtract(const Duration(days: 61))),
          isFalse,
        );
      }
      expect(shared.length, lessThan(
        sharedPeriodsWithin(periods, PartnerHistoryWindow.threeCycles, now)
            .length,
      ));
    });

    test('future-dated periods are never shared, and the count is capped', () {
      final many = [
        CycleEvent(id: 'future', startDate: now.add(const Duration(days: 5))),
        for (var i = 0; i < 20; i++)
          CycleEvent(
            id: 'x$i',
            startDate: now.subtract(Duration(days: 5 * i)),
          ),
      ];
      final shared =
          sharedPeriodsWithin(many, PartnerHistoryWindow.threeCycles, now);
      expect(shared.length, maxSharedPeriods);
      expect(shared.any((p) => p.start.isAfter(now)), isFalse);
    });

    test('an unlogged end stays unknown', () {
      final shared = sharedPeriodsWithin(
        [CycleEvent(id: 'a', startDate: DateTime(2026, 9, 30))],
        PartnerHistoryWindow.oneCycle,
        now,
      );
      expect(shared.single.end, isNull);
    });

    test('history travels in a code', () {
      final snap = PartnerSnapshot(
        createdAt: now,
        expiresAt: now.add(const Duration(days: 7)),
        periods: [SharedPeriod(DateTime(2026, 10, 1), DateTime(2026, 10, 5))],
      );
      final decoded = decodeShareCode(encodeShareCode(snap), now: now);
      expect(decoded.periods, snap.periods);
    });
  });

  group('period range', () {
    test('the next period is shared as a range around the estimate', () {
      final snap = buildPartnerSnapshot(
        prediction: prediction,
        todayLog: null,
        options: const PartnerSharingOptions(shareNextPeriod: true),
        ownerName: '',
        now: now,
      );
      expect(snap.nextPeriodEarliest!.isBefore(snap.nextPeriod!), isTrue);
      expect(snap.nextPeriodLatest!.isAfter(snap.nextPeriod!), isTrue);
    });

    test('spread follows recorded variation, held between 1 and 5 days', () {
      expect(partnerRangeSpread(1, 0), 3, reason: 'too little history');
      expect(partnerRangeSpread(6, 0.2), 1);
      expect(partnerRangeSpread(6, 2.4), 2);
      expect(partnerRangeSpread(6, 9), 5);
    });
  });

  group('migration from v1 switches', () {
    test('switched-on v1 choices carry over as consented categories', () {
      final legacy = <String, Object>{
        LegacyPartnerKeys.phase: true,
        LegacyPartnerKeys.mood: true,
        LegacyPartnerKeys.fertile: false,
        LegacyPartnerKeys.note: 'Pizza?',
      };
      final s = migrateLegacyPartnerSettings(
        readBool: (k) => legacy[k] as bool?,
        readString: (k) => legacy[k] as String?,
        now: now,
      );
      expect(s.isSetUp, isTrue);
      expect(s.categories, {
        PartnerCategory.phase,
        PartnerCategory.mood,
        PartnerCategory.name,
        PartnerCategory.note,
      });
      expect(s.note, 'Pizza?');
    });

    test('nothing switched on in v1 means setup is not complete', () {
      final s = migrateLegacyPartnerSettings(
        readBool: (_) => false,
        readString: (_) => null,
        now: now,
      );
      expect(s.isSetUp, isFalse);
      expect(s.categories, isEmpty);
    });

    test('the controller migrates once and keeps the v1 keys', () async {
      SharedPreferences.setMockInitialValues({
        LegacyPartnerKeys.nextPeriod: true,
      });
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final s = await container.read(partnerShareSettingsProvider.future);
      expect(s.categories, contains(PartnerCategory.periodEstimate));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(LegacyPartnerKeys.nextPeriod), isTrue);
      expect(
        PartnerShareSettings.decode(
          prefs.getString(PartnerShareSettingsController.storageKey),
        )!.isSetUp,
        isTrue,
      );
    });

    test('stored JSON round-trips; unknown categories and long text are '
        'dropped or clipped', () {
      final s = PartnerShareSettings(
        categories: {PartnerCategory.phase, PartnerCategory.history},
        historyWindow: PartnerHistoryWindow.threeCycles,
        note: 'Hi',
        consentedAt: now,
      );
      expect(PartnerShareSettings.decode(s.encode())!.toJson(), s.toJson());
      final odd = PartnerShareSettings.fromJson({
        'categories': ['phase', 'from_the_future', 42],
        'history': 'forever',
        'note': 'x' * 1000,
      });
      expect(odd.categories, {PartnerCategory.phase});
      expect(odd.historyWindow, PartnerHistoryWindow.oneCycle);
      expect(odd.note.length, PartnerShareSettings.maxNoteLength);
      expect(PartnerShareSettings.decode('not json'), isNull);
    });
  });

  group('a change of life stage', () {
    EstimatePolicy policy(EstimatePause pause) =>
        EstimatePolicy(stage: LifeStage.cycling, pause: pause);

    test('holds sharing until the owner agrees again, in both directions', () {
      final agreed = PartnerShareSettings(
        categories: const {PartnerCategory.mood},
        consentedAt: now,
        consentedStage: 'cycles',
      );
      expect(agreed.heldFor(policy(EstimatePause.none)), isFalse);
      expect(agreed.heldFor(policy(EstimatePause.pregnancy)), isTrue);
      expect(agreed.heldFor(policy(EstimatePause.postpartum)), isTrue);
      final pregnant = agreed.copyWith(consentedStage: 'pregnancy');
      expect(pregnant.heldFor(policy(EstimatePause.pregnancy)), isFalse);
      expect(pregnant.heldFor(policy(EstimatePause.postpartum)), isTrue);
      expect(pregnant.heldFor(policy(EstimatePause.none)), isTrue);
    });

    test('turning predictions off or using hormones is not a new stage', () {
      final agreed = PartnerShareSettings(consentedAt: now);
      expect(agreed.heldFor(policy(EstimatePause.hormonal)), isFalse);
      expect(agreed.heldFor(policy(EstimatePause.turnedOff)), isFalse);
      expect(
        agreed.heldFor(policy(EstimatePause.pregnancy)),
        isTrue,
        reason: 'consent from 2.x was given for a cycle',
      );
    });
  });

  test('regression: codes whose payload contains a dash still open', () {
    var dashed = 0;
    for (var i = 0; i < 60; i++) {
      final snap = PartnerSnapshot(
        createdAt: now,
        expiresAt: now.add(const Duration(days: 7)),
        note: 'n${'?' * (i % 17)}>>$i~~',
        ownerName: 'A$i',
      );
      final code = encodeShareCode(snap);
      if (code.substring(4, code.lastIndexOf('-')).contains('-')) dashed++;
      expect(decodeShareCode(code, now: now).note, snap.note);
    }
    expect(dashed, greaterThan(0), reason: 'the case must be exercised');
  });
}
