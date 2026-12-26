import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/modes/domain/conceive_guidance.dart';
import 'package:cyclecare/features/tracking/domain/cycle_analytics.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Sweep after review 3.1: the conceive dashboard and its chart gave fertile
// days while the period was late, or when no date could be estimated.
void main() {
  final today = DateTime(2026, 10, 3);

  ({List<CycleEvent> periods, CyclePrediction prediction}) at(int cycleDay) {
    final last = addCalendarDays(today, 1 - cycleDay);
    final periods = [
      for (var i = 0; i <= 6; i++)
        CycleEvent(
          id: 'p$i',
          startDate: addCalendarDays(last, -28 * i),
          endDate: addCalendarDays(last, -28 * i + 4),
        ),
    ];
    return (
      periods: periods,
      prediction: const CyclePredictionService().buildPrediction(
        periods: periods,
        preferences: const CyclePreferences(),
        referenceDate: today,
      )!,
    );
  }

  ConceiveChart? chart(int cycleDay) {
    final h = at(cycleDay);
    return ConceiveChart.from(
      analytics: CycleAnalytics(
        periods: h.periods,
        logs: [DailyLog(date: today, temperatureCelsius: 36.5)],
        preferences: const CyclePreferences(),
      ),
      prediction: h.prediction,
      showFertility: true,
      today: today,
    );
  }

  test('an ordinary day has fertile days and shading', () {
    expect(fertileDaysFrom(at(8).prediction, today), isNotNull);
    expect(chart(8)?.fertile, isNotNull);
  });

  for (final (name, day) in [('late', 36), ('timing unknown', 61)]) {
    test('$name: no fertile days and no shading', () {
      final p = at(day).prediction;
      expect(p.isLate || p.isTimingUnknown, isTrue);
      expect(fertileDaysFrom(p, today), isNull);
      expect(chart(day)?.fertile, isNull);
    });
  }
}
