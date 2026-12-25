// Run under several zones: TZ=America/New_York, Europe/London, Asia/Kolkata.
// Every date here sits beside a clock change in one of them.
import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_analytics.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_phase_model.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/cycle_samples.dart';
import 'package:cyclecare/features/tracking/domain/ovulation_signals.dart';
import 'package:cyclecare/widgets/cycle_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The days before the US and EU changes, spring 2025 and 2026.
  final springs = [DateTime(2026, 3, 1), DateTime(2025, 3, 15)];

  test('month grids have 42 consecutive days', () {
    for (var month = 1; month <= 24; month++) {
      final days = CycleCalendar.visibleDays(
        DateTime(2026, month),
        WeekStart.monday,
      );
      expect(days.first.weekday, DateTime.monday);
      for (var i = 0; i < days.length; i++) {
        expect(days[i].hour, 0);
        expect(days[i], addCalendarDays(days.first, i));
      }
      expect(days.toSet().length, 42);
    }
  });

  test('a 28-day cycle across a change is 28 days', () {
    for (final start in springs) {
      final periods = [
        CycleEvent(id: 'a', startDate: start),
        CycleEvent(id: 'b', startDate: addCalendarDays(start, 28)),
      ];
      final through = addCalendarDays(start, 30);
      expect(
        CycleSamples(periods, through: through).completed.single.length,
        28,
      );
      final prediction = const CyclePredictionService().buildPrediction(
        periods: periods.take(1).toList(),
        preferences: const CyclePreferences(),
        referenceDate: addCalendarDays(start, 27),
      )!;
      expect(prediction.cycleDay, 28);
      final model = CyclePhaseModel.fromPrediction(
        prediction,
        today: addCalendarDays(start, 27),
      );
      expect(model.cycleStart, start);
      expect(model.dayToday, 28);
    }
  });

  test('streaks, phases and temperature shifts survive the change', () {
    for (final start in springs) {
      final logs = [
        for (var i = 0; i < 28; i++)
          DailyLog(
            date: addCalendarDays(start, i),
            symptoms: const ['Cramps'],
            temperatureCelsius: i < 14 ? 36.4 : 36.8,
            temperatureContext: const ['Usual conditions'],
          ),
      ];
      final periods = [
        CycleEvent(id: 'b', startDate: addCalendarDays(start, 28)),
        CycleEvent(id: 'a', startDate: start),
      ];
      final analytics = CycleAnalytics(
        periods: periods,
        logs: logs,
        preferences: const CyclePreferences(),
      );
      expect(
        analytics.loggingStreak(reference: addCalendarDays(start, 27)),
        28,
      );
      final phases = analytics.phaseByDate();
      expect(logs.where((l) => phases.containsKey(l.date)).length, 28);
      expect(
        sustainedTemperatureRise({
          for (final log in logs) log.date: log.temperatureCelsius!,
        }),
        addCalendarDays(start, 14),
      );
    }
  });

  test('a pill pack advances one position a day', () {
    for (final start in springs) {
      final pack = PillPackSettings(packStart: start);
      for (var i = 0; i < 28; i++) {
        expect(pack.dayOfPack(addCalendarDays(start, i)), i + 1);
      }
    }
  });
}
