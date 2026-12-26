import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/partner/application/partner_reminder.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_day.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Day 10 of a regular 28-day cycle.
  final now = DateTime(2026, 10, 10, 9);
  final today = calendarDay(now);
  final periods = [
    for (var i = 0; i < 6; i++)
      CycleEvent(
        id: 'p$i',
        startDate: DateTime(2026, 10, 1 - 28 * i),
        endDate: DateTime(2026, 10, 5 - 28 * i),
      ),
  ];
  final prediction = const CyclePredictionService().buildPrediction(
    periods: periods,
    preferences: const CyclePreferences(),
    referenceDate: now,
  )!;

  const everything = PartnerSharingOptions(
    sharePhase: true,
    shareNextPeriod: true,
    shareMood: true,
    shareFertileWindow: true,
    shareOvulation: true,
    sharePms: true,
    shareSupportTip: true,
    shareHistory: true,
    helps: {HelpIdea.heat},
  );

  PartnerSnapshot build(
    PartnerSharingOptions options, {
    EstimatePolicy policy = const EstimatePolicy(stage: LifeStage.cycling),
    DateTime? at,
  }) => buildPartnerSnapshot(
    prediction: at == null
        ? prediction
        : const CyclePredictionService().buildPrediction(
            periods: periods,
            preferences: const CyclePreferences(),
            referenceDate: at,
          ),
    todayLog: DailyLog(date: now, mood: 'Calm'),
    options: options,
    ownerName: '',
    now: at ?? now,
    policy: policy,
    periods: periods,
  );

  group('regression B7: each day is worked out from the shared dates', () {
    test('the cycle day and phase move on, marked as estimates', () {
      final s = PartnerSnapshot.fromJson(
        build(everything).toJson().cast<String, dynamic>(),
      );
      final first = PartnerDay.of(s, today);
      expect(first.isSnapshotDay, isTrue);
      expect(first.cycleDay, 10);
      expect(first.phase, CyclePhase.follicular);
      final later = PartnerDay.of(s, addCalendarDays(today, 9));
      expect(later.isSnapshotDay, isFalse);
      expect(later.cycleDay, 19);
      expect(later.phase, CyclePhase.luteal);
    });

    test('it stops where only the owner could know', () {
      final s = build(everything);
      final lastDay = addCalendarDays(s.nextPeriodEarliest!, -1);
      expect(PartnerDay.of(s, lastDay).waiting, isFalse);
      final after = PartnerDay.of(s, addCalendarDays(lastDay, 1));
      expect(after.waiting, isTrue);
      expect(after.cycleDay, isNull);
      expect(after.phase, isNull);
    });

    test('without the period estimate it stops after a week, whatever the '
        'estimate is', () {
      for (final day in [10, 24]) {
        final at = DateTime(2026, 10, day, 9);
        final s = build(const PartnerSharingOptions(sharePhase: true), at: at);
        expect(s.nextPeriod, isNull);
        expect(s.knownUntil, DateTime(2026, 10, day + 7));
      }
    });

    test('a phone still on the day before shows the update as it is', () {
      final day = PartnerDay.of(build(everything), addCalendarDays(today, -1));
      expect(day.isSnapshotDay, isTrue);
      expect(day.cycleDay, 10);
    });

    test('a code from 2.x still moves its cycle day on', () {
      final old = PartnerSnapshot.fromJson({
        'c': now.millisecondsSinceEpoch,
        'x': now.add(const Duration(days: 7)).millisecondsSinceEpoch,
        'ph': 'Follicular',
        'cd': 10,
        'np': '2026-10-29',
      });
      final day = PartnerDay.of(old, addCalendarDays(today, 3));
      expect(day.cycleDay, 13);
      expect(day.phase, isNull, reason: 'it did not say when phases change');
    });
  });

  group('the estimate policy decides what exists', () {
    test('pregnancy and the time after it carry no cycle at all', () {
      for (final pause in [EstimatePause.pregnancy, EstimatePause.postpartum]) {
        final keys = build(
          everything,
          policy: EstimatePolicy(
            stage: LifeStage.pregnant,
            pause: pause,
            period: false,
            fertility: false,
            late: false,
          ),
        ).toJson().keys.toSet();
        // 'q': no estimate, as for a late period.
        expect(keys, {'c', 'x', 'd', 'm', 't', 'h', 'q'});
      }
    });

    test('hormonal contraception: no phase and no fertile days', () {
      final s = build(
        everything,
        policy: const EstimatePolicy(
          stage: LifeStage.cycling,
          pause: EstimatePause.hormonal,
          fertility: false,
          late: false,
        ),
      );
      expect(s.phase, isNull);
      expect(s.phaseStarts, isNull);
      expect(s.part, PartnerPart.between);
      expect(s.fertileStart, isNull);
      expect(s.ovulation, isNull);
      expect(s.cycleDay, 10);
      expect(s.nextPeriod, isNotNull);
    });

    test('predictions off: recorded facts only', () {
      final s = build(
        everything,
        policy: const EstimatePolicy(
          stage: LifeStage.cycling,
          pause: EstimatePause.turnedOff,
          period: false,
          fertility: false,
          late: false,
        ),
      );
      for (final v in [s.phase, s.nextPeriod, s.pmsStart, s.forecasts, s.fertileStart]) {
        expect(v, isNull);
      }
      expect(s.cycleDay, 10);
    });
  });

  test('later periods travel as ranges', () {
    final s = build(everything);
    expect(s.forecasts, hasLength(2));
    for (final f in s.forecasts!) {
      expect(f.start.isAfter(s.nextPeriodLatest!), isTrue);
      expect(f.end!.isAfter(f.start), isTrue);
    }
  });

  test('regression B21: one odd field does not lose the rest', () {
    final s = PartnerSnapshot.fromJson({
      'c': now.millisecondsSinceEpoch,
      'x': now.millisecondsSinceEpoch,
      'cd': 'ten',
      'np': 42,
      's': ['Cramps', 7],
      'pb': ['Luteal/2026-10-12', 'nonsense', null],
      'h': ['heat', 'from_the_future'],
      'm': 'Calm',
    });
    expect(s.cycleDay, isNull);
    expect(s.nextPeriod, isNull);
    expect(s.symptoms, ['Cramps']);
    expect(s.phaseStarts, hasLength(1));
    expect(s.helps, [HelpIdea.heat]);
    expect(s.mood, 'Calm');
  });

  test('the countdown says what is known and no more', () {
    final s = PartnerSnapshot(
      createdAt: now,
      expiresAt: now,
      nextPeriod: DateTime(2026, 10, 20),
      nextPeriodEarliest: DateTime(2026, 10, 18),
      nextPeriodLatest: DateTime(2026, 10, 22),
    );
    String on(int day) =>
        PartnerPeriodOutlook.of(s, DateTime(2026, 10, day))!.headline;
    expect(on(10), 'In 8 to 12 days');
    expect(on(18), 'Could start any day now');
    expect(on(22), 'Could start today');
    expect(PartnerPeriodOutlook.of(s, DateTime(2026, 10, 23)), isNull);
    final after = PartnerDay.of(s, DateTime(2026, 10, 25));
    expect(after.title, 'No estimate right now');
    expect(PartnerPeriodOutlook.of(s, today)!.dates, '18 Oct to 22 Oct');
  });

  test('reminders: before the next shared range, in the future, one at a time, '
      'from a fresh update', () {
    const on = PartnerReminderSettings(enabled: true, daysBefore: 2, hour: 9);
    PartnerSnapshot s(DateTime expires) => PartnerSnapshot(
      createdAt: now,
      expiresAt: expires,
      nextPeriod: DateTime(2026, 10, 12),
      nextPeriodEarliest: DateTime(2026, 10, 11),
      forecasts: [
        SharedPeriod(DateTime(2026, 10, 24), DateTime(2026, 10, 28)),
        SharedPeriod(DateTime(2026, 11, 20), DateTime(2026, 11, 26)),
      ],
    );
    final valid = s(DateTime(2026, 11, 14));
    // The first one is over already. Only the one after it is planned.
    expect(PartnerReminders.plan(valid, on, now), [DateTime(2026, 10, 22, 9)]);
    // It would ring 14 days after the update, which may not hold by then.
    expect(
      PartnerReminders.plan(
        valid,
        on.copyWith(daysBefore: 0),
        DateTime(2026, 10, 11, 10),
      ),
      isEmpty,
    );
    // Nor is an old update used at all.
    expect(
      PartnerReminders.plan(valid, on, DateTime(2026, 10, 25)),
      isEmpty,
    );
    expect(
      PartnerReminders.plan(valid, const PartnerReminderSettings(), now),
      isEmpty,
    );
    expect(PartnerReminders.plan(s(now), on, now), isEmpty);
    expect(PartnerReminders.plan(null, on, now), isEmpty);
    expect('${PartnerReminders.title} ${PartnerReminders.body}'.toLowerCase(),
        isNot(matches('period|cycle |partner')));
  });
}
