import 'cycle_models.dart';

/// Where someone is right now, as far as estimates are concerned.
///
/// One answer for the whole app. Home, calendar, widgets, reminders, the
/// companion and partner sharing all read [EstimatePolicy]; none of them
/// decides for itself whether an estimate makes sense.
enum LifeStage {
  cycling,
  tryingToConceive,
  pregnant,

  /// After a birth, or after a pregnancy ended, until a period is recorded.
  postpartum,
  perimenopause,
}

/// Why an estimate is not shown.
enum EstimatePause { none, pregnancy, postpartum, hormonal, turnedOff }

/// Which estimates may be shown, scheduled or shared.
class EstimatePolicy {
  const EstimatePolicy({
    required this.stage,
    this.pause = EstimatePause.none,
    this.period = true,
    this.fertility = true,
    this.late = true,
  });

  final LifeStage stage;
  final EstimatePause pause;

  /// Next-period estimates, the premenstrual window and phase names.
  final bool period;

  /// Ovulation and the fertile window.
  final bool fertility;

  /// "Later than expected" and long-gap notices.
  final bool late;

  /// Phase names describe an ovulating cycle, so they need both.
  bool get phases => period && pause == EstimatePause.none;

  /// One honest sentence for the place an estimate would have been.
  String? get explanation => switch (pause) {
    EstimatePause.none => null,
    EstimatePause.pregnancy =>
      'Period and fertility estimates are paused during pregnancy.',
    EstimatePause.postpartum =>
      'Estimates are paused until your periods return.',
    EstimatePause.hormonal =>
      'Hormonal contraception changes or stops ovulation, so CycleCare does '
          'not estimate fertile days while you use it.',
    EstimatePause.turnedOff => 'You turned period predictions off.',
  };
}

/// Resolves the policy from what is recorded. Pure, so every rule is tested.
EstimatePolicy resolveEstimatePolicy({
  required TrackingGoal goal,
  required bool pregnancyActive,
  required bool postpartum,
  required bool hormonalContraception,
  required bool predictPeriods,
  bool showFertility = true,
}) {
  if (pregnancyActive || goal == TrackingGoal.pregnancy) {
    return const EstimatePolicy(
      stage: LifeStage.pregnant,
      pause: EstimatePause.pregnancy,
      period: false,
      fertility: false,
      late: false,
    );
  }
  if (postpartum) {
    return const EstimatePolicy(
      stage: LifeStage.postpartum,
      pause: EstimatePause.postpartum,
      period: false,
      fertility: false,
      late: false,
    );
  }
  final stage = switch (goal) {
    TrackingGoal.tryingToConceive => LifeStage.tryingToConceive,
    TrackingGoal.perimenopause => LifeStage.perimenopause,
    _ => LifeStage.cycling,
  };
  if (!predictPeriods) {
    return EstimatePolicy(
      stage: stage,
      pause: EstimatePause.turnedOff,
      period: false,
      fertility: false,
      late: false,
    );
  }
  if (hormonalContraception) {
    return EstimatePolicy(
      stage: stage,
      pause: EstimatePause.hormonal,
      fertility: false,
      late: false,
    );
  }
  return EstimatePolicy(
    stage: stage,
    fertility: showFertility,
    // A missed period is expected in perimenopause; it is not "late".
    late: stage != LifeStage.perimenopause,
  );
}
