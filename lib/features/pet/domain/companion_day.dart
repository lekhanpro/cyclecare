import '../../../core/utils/calendar_day.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_analytics.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_phase_model.dart';
import '../../tracking/domain/cycle_prediction_service.dart';
import '../../tracking/domain/life_stage.dart';
import 'companion_record.dart';

/// Today, as the companion sees it. Everything on the Care tab reads this, so
/// one place decides what may be said and how gently.
class CompanionDay {
  CompanionDay({
    required this.today,
    required this.policy,
    required this.records,
    required this.periods,
    required this.cycles,
    this.phases = const {},
    this.prediction,
    this.phaseModel,
    this.cycleDay,
    this.periodDay,
    this.periodRecorded = false,
    this.loss = false,
    this.privacyMode = false,
    this.showOvulation = true,
  });

  /// Builds the day from the tracker. [loss] is a pregnancy that ended without
  /// a birth and no period since.
  factory CompanionDay.from(
    CycleTrackerState tracker, {
    required DateTime today,
    required EstimatePolicy policy,
    bool loss = false,
    bool privacyMode = false,
    bool showOvulation = true,
  }) {
    final records = <DateTime, CompanionRecord>{};
    for (final log in tracker.logs) {
      final record = CompanionRecord.from(log);
      if (record == null || record.date.isAfter(today)) continue;
      records[record.date] = record;
    }
    final starts = [
      for (final p in tracker.periods)
        if (!calendarDay(p.startDate).isAfter(today)) calendarDay(p.startDate),
    ]..sort();
    final paused = _calendarOnly(policy);
    final day = starts.isEmpty || paused
        ? null
        : calendarDaysBetween(starts.last, today) + 1;
    final active = paused ? null : tracker.activePeriod;
    // An ovulation test is private, and it moves the estimate and the phases
    // worked out for past cycles. The companion works them out without it.
    final private = tracker.logs.any((log) => log.ovulationTest != null);
    final open = private
        ? [for (final log in tracker.logs) log.copyWith(ovulationTest: null)]
        : tracker.logs;
    final analytics = private
        ? CycleAnalytics(
            periods: tracker.periods,
            logs: open,
            preferences: tracker.preferences,
          )
        : tracker.analytics;
    final prediction = private && tracker.prediction != null
        ? const CyclePredictionService().buildPrediction(
            periods: tracker.periods,
            preferences: tracker.preferences,
            logs: open,
            referenceDate: today,
            context: tracker.context,
          )
        : tracker.prediction;
    final recorded =
        active != null &&
        (active.recordedToday || (records[today]?.bled ?? false));
    // The rest of a period that began is expected, until it should be over or
    // today is recorded as a day without bleeding.
    final expected =
        active != null &&
        !recorded &&
        !active.askIfEnded &&
        records[today]?.flow != FlowIntensity.none;
    return CompanionDay(
      today: today,
      policy: policy,
      records: records,
      periods: tracker.periods,
      cycles: analytics.cycleHistory(),
      phases: policy.phases ? analytics.phaseByDate() : const {},
      prediction: prediction,
      phaseModel: policy.phases
          ? CyclePhaseModel.maybeFromPrediction(
              prediction,
              today: today,
              showFertileWindow: policy.fertility,
              showOvulation: policy.fertility && showOvulation,
            )
          : null,
      cycleDay: day != null && day <= longestBed ? day : null,
      periodDay: recorded || expected ? active.day : null,
      periodRecorded: recorded,
      loss: loss,
      privacyMode: privacyMode,
      showOvulation: policy.fertility && showOvulation,
    );
  }

  /// A longer gap than this is laid out by month. A bed of a hundred days is
  /// not readable, and it may hold a pregnancy or periods that went unlogged.
  static const int longestBed = 60;

  final DateTime today;
  final EstimatePolicy policy;

  /// By day, today and earlier.
  final Map<DateTime, CompanionRecord> records;
  final List<CycleEvent> periods;

  /// Completed cycles, newest first.
  final List<CycleRecord> cycles;

  /// Phase of each day in a completed cycle, as Insights works it out.
  final Map<DateTime, CyclePhase> phases;
  final CyclePrediction? prediction;
  final CyclePhaseModel? phaseModel;

  /// Day of the cycle, when there is one worth naming.
  final int? cycleDay;

  /// Day of the period going on today.
  final int? periodDay;

  /// Bleeding is recorded for today, not only expected.
  final bool periodRecorded;
  final bool loss;
  final bool privacyMode;
  final bool showOvulation;

  static bool _calendarOnly(EstimatePolicy policy) =>
      policy.stage == LifeStage.pregnant ||
      policy.stage == LifeStage.postpartum;

  /// No cycle, period or phase is mentioned at all.
  bool get calendarOnly => _calendarOnly(policy);

  CompanionRecord? get todayRecord => records[today];
  bool get loggedToday => todayRecord != null;

  /// Nothing was ever recorded that the garden could show.
  bool get isNew => records.isEmpty;

  /// A day to be soft about: strong pain, or a period.
  bool get gentle => highPain || periodDay != null;
  bool get highPain => todayRecord?.highPain ?? false;

  /// The estimated phase, or null whenever naming one would be a guess too
  /// far: late, unknown, paused, or past the usual length.
  CyclePhase? get phase {
    if (periodDay != null) return CyclePhase.menstrual;
    final model = phaseModel;
    if (model == null || cycleDay == null) return null;
    if (!_timed || model.dayToday > model.cycleLength) return null;
    final phase = model.currentPhase;
    // The bleeding that was expected is not a period that was recorded.
    if (phase == CyclePhase.menstrual) return null;
    if (phase == CyclePhase.ovulation && !showOvulation) return null;
    return phase;
  }

  /// Whether the estimate of the cycle going on may be used: not late, and
  /// with a date that can be estimated at all.
  bool get _timed =>
      !(prediction?.isLate ?? false) && !(prediction?.isTimingUnknown ?? false);

  /// The phase of any day in a cycle bed, for the colour of its stone. The
  /// cycle going on only while its estimate holds.
  CyclePhase? phaseOn(DateTime date) {
    final phase =
        phases[date] ?? (_timed ? phaseModel?.segmentFor(date)?.phase : null);
    return phase == CyclePhase.ovulation && !showOvulation ? null : phase;
  }

  /// "Day 2, period" or "Day 16, luteal (estimated)". Null when there is
  /// nothing to say beyond the date.
  String? get label {
    if (periodDay case final day?) {
      return 'Day $day, period${periodRecorded ? '' : ' (expected)'}';
    }
    final day = cycleDay;
    if (day == null) return null;
    return switch (phase) {
      null => 'Day $day',
      final phase => 'Day $day, ${phase.label.toLowerCase()} (estimated)',
    };
  }

  /// Completed cycles short enough to compare day by day, newest first.
  List<CycleRecord> get comparableCycles => [
    for (final c in cycles)
      if (c.length <= longestBed) c,
  ];
}
