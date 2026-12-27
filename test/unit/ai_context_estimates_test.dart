import 'package:cyclecare/core/services/ai_service.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Sweep after review 3.1: the assistant's shared records sent a fertile
// window while late, and a countdown when no date can be estimated.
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

  String sent(int cycleDay) {
    final h = at(cycleDay);
    return const AIContextBuilder()
        .buildUserContext(
          periods: h.periods,
          recentLogs: const [],
          prediction: h.prediction,
        )
        .map((m) => m.values.join(' '))
        .join('\n');
  }

  test('an ordinary day sends the fertile window', () {
    expect(sent(10), contains('Fertile window'));
  });

  test('late: no fertile window, and it says late', () {
    final text = sent(36);
    expect(text, isNot(contains('Fertile window')));
    expect(text, contains('later than estimated'));
  });

  test('timing unknown: no countdown', () {
    final text = sent(61);
    expect(text, isNot(contains('Days until next period')));
    expect(text, isNot(contains('Fertile window')));
  });
}
