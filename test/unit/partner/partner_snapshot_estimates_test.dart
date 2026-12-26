import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 3.1, finding 10: a partner sees no estimate the owner is not shown.
void main() {
  final now = DateTime(2026, 10, 3, 9);
  final today = calendarDay(now);

  CyclePrediction predict(List<int> lengths, {required int cycleDay}) {
    var start = addCalendarDays(today, 1 - cycleDay);
    final periods = [
      CycleEvent(
        id: 'p0',
        startDate: start,
        endDate: addCalendarDays(start, 4),
      ),
    ];
    for (final (i, length) in lengths.indexed) {
      start = addCalendarDays(start, -length);
      periods.add(
        CycleEvent(
          id: 'p${i + 1}',
          startDate: start,
          endDate: addCalendarDays(start, 4),
        ),
      );
    }
    return const CyclePredictionService().buildPrediction(
      periods: periods,
      preferences: const CyclePreferences(),
      referenceDate: now,
    )!;
  }

  const everything = PartnerSharingOptions(
    sharePhase: true,
    shareNextPeriod: true,
    shareFertileWindow: true,
    shareOvulation: true,
    sharePms: true,
  );

  PartnerSnapshot snap(CyclePrediction p) => buildPartnerSnapshot(
    prediction: p,
    todayLog: null,
    options: everything,
    ownerName: 'Ava',
    now: now,
  );

  test('timing unknown: only the cycle day is shared', () {
    // Sixty days since the last start after 28-day cycles: the forecast no
    // longer gives a date, and asks instead.
    final p = predict(const [28, 28, 28, 28, 28], cycleDay: 61);
    expect(p.isTimingUnknown, isTrue, reason: 'the case being tested');
    final s = snap(p);
    expect(s.cycleDay, 61);
    for (final value in [
      s.phase,
      s.phaseStarts,
      s.nextPeriod,
      s.nextPeriodEarliest,
      s.nextPeriodLatest,
      s.forecasts,
      s.fertileStart,
      s.fertileEnd,
      s.ovulation,
      s.pmsStart,
      s.pmsEnd,
    ]) {
      expect(value, isNull);
    }
  });

  test('late: no phase and no fertile days for the late cycle', () {
    final p = predict(const [28, 28, 28, 28, 28, 28], cycleDay: 36);
    expect(p.isLate, isTrue, reason: 'the case being tested');
    final s = snap(p);
    expect(s.phase, isNull);
    expect(s.phaseStarts, isNull);
    expect(s.fertileStart, isNull);
    expect(s.fertileEnd, isNull);
    expect(s.ovulation, isNull);
    expect(s.cycleDay, 36);
    // That it is late is what the owner sees too.
    expect(s.daysLate, isNotNull);
  });

  test('an ordinary day still shares what is switched on', () {
    final s = snap(predict(const [28, 28, 28, 28, 28, 28], cycleDay: 10));
    expect(s.phase, isNotNull);
    expect(s.fertileStart, isNotNull);
    expect(s.nextPeriod, isNotNull);
  });
}
