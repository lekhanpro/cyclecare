import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/pet/domain/companion_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';

/// 26 December 2026, a Saturday.
final today = DateTime(2026, 12, 26);

DateTime ago(int days) => addCalendarDays(today, -days);

const cycling = EstimatePolicy(stage: LifeStage.cycling);
const pregnant = EstimatePolicy(
  stage: LifeStage.pregnant,
  pause: EstimatePause.pregnancy,
  period: false,
  fertility: false,
  late: false,
);
const postpartum = EstimatePolicy(
  stage: LifeStage.postpartum,
  pause: EstimatePause.postpartum,
  period: false,
  fertility: false,
  late: false,
);
const hormonal = EstimatePolicy(
  stage: LifeStage.cycling,
  pause: EstimatePause.hormonal,
  fertility: false,
  late: false,
);

/// Periods of five days, [cycles] complete ones of 28 days, today on
/// [cycleDay].
List<CycleEvent> periods({int cycleDay = 10, int cycles = 4}) => [
  for (var i = 0; i <= cycles; i++)
    CycleEvent(
      id: 'p$i',
      startDate: ago(cycleDay - 1 + i * 28),
      endDate: i == 0 && cycleDay <= 5
          ? null
          : ago(cycleDay - 1 + i * 28 - 4),
      confirmedThrough: i == 0 && cycleDay <= 5 ? today : null,
    ),
];

CycleTrackerState tracker({
  List<CycleEvent> periods = const [],
  List<DailyLog> logs = const [],
}) => CycleTrackerState(
  periods: periods,
  logs: logs,
  preferences: const CyclePreferences(),
  prediction: const CyclePredictionService().buildPrediction(
    periods: periods,
    preferences: const CyclePreferences(),
    logs: logs,
    referenceDate: today,
  ),
  selectedDate: today,
  today: today,
);

CompanionDay companionDay({
  List<CycleEvent> periods = const [],
  List<DailyLog> logs = const [],
  EstimatePolicy policy = cycling,
  bool loss = false,
  bool privacyMode = false,
}) => CompanionDay.from(
  tracker(periods: periods, logs: logs),
  today: today,
  policy: policy,
  loss: loss,
  privacyMode: privacyMode,
);
