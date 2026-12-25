import 'package:cyclecare/features/tracking/domain/cycle_analytics.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/insights_extras.dart';
import 'package:flutter_test/flutter_test.dart';

/// Five period starts, so four completed cycles of 28, 30, 26 and 28 days:
///   Jan 1 → Jan 29 → Feb 28 → Mar 26 → Apr 23 (in progress)
final _starts = [
  DateTime(2026, 1, 1),
  DateTime(2026, 1, 29),
  DateTime(2026, 2, 28),
  DateTime(2026, 3, 26),
  DateTime(2026, 4, 23),
];

CycleAnalytics _analytics({List<DailyLog> logs = const [], int cycles = 5}) {
  final starts = _starts.take(cycles).toList();
  return CycleAnalytics(
    periods: [
      for (var i = 0; i < starts.length; i++)
        CycleEvent(
          id: 'p$i',
          startDate: starts[i],
          endDate: starts[i].add(const Duration(days: 4)),
        ),
    ],
    logs: logs,
    preferences: const CyclePreferences(),
  );
}

void main() {
  group('regularityScore', () {
    test('a 4-day range is regular, with the numbers behind it', () {
      final r = regularityScore(_analytics())!;
      expect(r.bucket, Regularity.regular);
      expect(r.cycles, 4);
      expect(r.shortest, 26);
      expect(r.longest, 30);
      expect(r.spreadDays, closeTo(1.414, 0.01));
    });

    test('needs at least three completed cycles', () {
      expect(regularityScore(_analytics(cycles: 3)), isNull); // 2 cycles
      expect(regularityScore(_analytics(cycles: 4)), isNotNull); // 3 cycles
    });

    test('can look at recent cycles only', () {
      // The first cycle, 28 days, is left out: 30, 26 and 28 remain.
      final r = regularityScore(_analytics(), last: 3)!;
      expect(r.cycles, 3);
      expect((r.shortest, r.longest), (26, 30));
    });
  });

  group('predictionAccuracy', () {
    test('replays each cycle against the live predictor with earlier history', () {
      final p = predictionAccuracy(_analytics())!;
      // Cycle 3 predicted from mean(28, 30) = 29, actual 26: three days early.
      // Cycle 4 predicted from mean(28, 30, 26) = 28, actual 28: exact.
      expect(p.checks.map((c) => c.errorDays), [-3, 0]);
      expect(p.averageAbsoluteError, 1.5);
      expect(p.withinTwoDays, 1);
    });

    test('checking only recent periods gives the same recent answers', () {
      final all = predictionAccuracy(_analytics())!;
      final last = predictionAccuracy(_analytics(), last: 1)!;
      expect(last.checks.single.actualNext, all.checks.last.actualNext);
      expect(last.checks.single.errorDays, all.checks.last.errorDays);
    });
  });
}
