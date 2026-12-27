import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_phase_model.dart';
import '../../tracking/domain/life_stage.dart';
import '../../tracking/domain/logging_catalog.dart';
import '../../tracking/domain/tracking_options.dart';
import '../application/partner_sharing_controller.dart';
import 'partner_help.dart';
import 'partner_share_code.dart';
import 'partner_share_settings.dart';

// Builds what the partner will see from the owner's data and switches.
//
// This one function feeds the preview, the one-off code and every live upload,
// so the preview cannot drift from what is sent. Only fields whose switch is on
// are ever read, and [EstimatePolicy] decides whether an estimate exists at all.

/// How long a one-off code stays valid.
const shareCodeLifetime = Duration(days: 7);

/// How long a live snapshot may be shown without a newer one. The partner's
/// phone works out each day from it, so it does not go wrong after a quiet week.
const liveSnapshotLifetime = Duration(days: 35);

/// Most recorded periods a snapshot carries, whatever the window.
const int maxSharedPeriods = 6;

/// Forecasts beyond the next period.
const int maxSharedForecasts = 2;

/// How far ahead phases travel when the period estimate itself is not shared:
/// enough for a week without an update, without giving the estimate away.
const int _phaseHorizonDays = 7;

PartnerSnapshot buildPartnerSnapshot({
  required CyclePrediction? prediction,
  required DailyLog? todayLog,
  required PartnerSharingOptions options,
  required String ownerName,
  required DateTime now,
  EstimatePolicy policy = const EstimatePolicy(stage: LifeStage.cycling),
  List<CycleEvent> periods = const [],
  PartnerHistoryWindow historyWindow = PartnerHistoryWindow.todayOnly,
  Duration lifetime = shareCodeLifetime,
}) {
  final today = calendarDay(now);
  final log = todayLog;
  final note = options.note.trim();

  // During and after a pregnancy the cycle on record is not the current one.
  final cycling =
      policy.pause != EstimatePause.pregnancy &&
      policy.pause != EstimatePause.postpartum;
  // Nothing at all about the cycle once it varies too much for a date or the
  // estimated range is over. A cycle day of 40 announces a late period as well
  // as the words would, and the person may not have told anybody yet.
  final p =
      cycling &&
          prediction != null &&
          !prediction.isTimingUnknown &&
          !_rangeOver(prediction, today)
      ? prediction
      : null;
  final estimate = policy.period ? p : null;
  final fertility = policy.fertility ? p : null;

  final range = estimate == null ? null : partnerPeriodRange(estimate);
  final shareRange = options.shareNextPeriod && range != null;

  // Phase names and their dates give the fertile days away, so they travel only
  // with a fertility estimate. Otherwise it is the part of the cycle, which looks
  // the same whether or not hormonal contraception is used.
  final phases =
      options.sharePhase &&
      (options.shareFertileWindow || options.shareOvulation) &&
      policy.phases &&
      p != null;
  final part = options.sharePhase && !phases && estimate != null
      ? _partOn(estimate, today)
      : null;
  final cycleDay = options.sharePhase ? p?.cycleDay : null;
  final knownUntil = cycleDay == null
      ? null
      : _knownUntil(today, range, wholeCycle: options.shareNextPeriod);
  final fertileStart = options.shareFertileWindow
      ? fertility?.fertileWindowStart
      : null;
  final ovulation = options.shareOvulation ? fertility?.ovulationDate : null;
  final pmsStart = options.sharePms ? estimate?.pmsWindowStart : null;
  final aboutCycle =
      options.sharePhase ||
      options.shareNextPeriod ||
      options.shareFertileWindow ||
      options.shareOvulation ||
      options.sharePms;

  final symptoms = [
    if (options.shareSymptoms)
      for (final symptom in log?.symptoms ?? const <String>[])
        if (_mayShareSymptom(symptom)) symptom,
  ];
  final moods = [
    if (options.shareMood)
      for (final mood in log?.moods ?? const <String>[])
        if (_mayShareMood(mood)) mood,
  ];

  // Noon, whatever the time is: an update must not say when the phone was in
  // somebody's hand.
  final made = DateTime(today.year, today.month, today.day, 12);
  return PartnerSnapshot(
    createdAt: made,
    expiresAt: made.add(lifetime),
    day: today,
    ownerName: ownerName.trim().isEmpty ? null : ownerName.trim(),
    phase: phases
        ? p.currentPhase.label
        : part == PartnerPart.period
        ? CyclePhase.menstrual.label
        : null,
    part: part,
    cycleDay: cycleDay,
    cycleStart: cycleDay == null ? null : addCalendarDays(today, 1 - cycleDay),
    phaseStarts: phases ? _phaseStarts(p, today, knownUntil!) : null,
    partStarts: part == null
        ? null
        : _partStarts(estimate!, part, today, knownUntil!),
    knownUntil: knownUntil,
    nextPeriod: shareRange ? estimate!.nextPeriodStart : null,
    nextPeriodEarliest: shareRange ? range.$1 : null,
    nextPeriodLatest: shareRange ? range.$2 : null,
    forecasts: shareRange
        ? [
            for (final f
                in estimate!.upcomingCycles
                    .where((f) => f.periodStart.isAfter(range.$2))
                    .take(maxSharedForecasts))
              SharedPeriod(f.periodStartEarliest, f.periodStartLatest),
          ]
        : null,
    periods: options.shareHistory && cycling
        ? sharedPeriodsWithin(periods, historyWindow, now)
        : null,
    fertileStart: fertileStart,
    fertileEnd: options.shareFertileWindow ? fertility?.fertileWindowEnd : null,
    ovulation: ovulation,
    pmsStart: pmsStart,
    pmsEnd: options.sharePms ? estimate?.pmsWindowEnd : null,
    noEstimate:
        aboutCycle &&
        cycleDay == null &&
        !shareRange &&
        fertileStart == null &&
        ovulation == null &&
        pmsStart == null,
    // Every mood of the day travels in the one mood field, as it always has.
    mood: moods.isEmpty ? null : moods.join(', '),
    symptoms: symptoms.isEmpty ? null : symptoms,
    painLevel: options.sharePain && log != null ? log.painLevel : null,
    supportTip: !options.shareSupportTip
        ? null
        : phases
        ? supportTipFor(p.currentPhase)
        : partnerTipsForPart(part).first.text,
    note: note.isEmpty ? null : note,
    noteDay: note.isEmpty || options.noteAt == null
        ? null
        : calendarDay(options.noteAt!),
    helps: options.helps.isEmpty
        ? null
        : [
            for (final idea in HelpIdea.values)
              if (options.helps.contains(idea)) idea,
          ],
    about: options.about.isEmpty ? null : options.about,
  );
}

/// Moods that never leave the phone. They are about sex.
const Set<String> neverSharedMoods = {'Sexy', 'Horny'};

/// Symptoms that never leave the phone. They are about sex or intimate parts,
/// give ovulation away, tell of bleeding outside a period (which can mean new
/// contraception or a pregnancy), or name weight, which we say is never shared.
const Set<String> neverSharedSymptoms = {
  'Vaginal dryness',
  'Vaginal irritation',
  'Ovulation pain',
  'Breast texture changes',
  'Bleeding',
  'Spotting',
  'Weight gain',
};

/// Only moods the app offers. A word from an import could say anything.
bool _mayShareMood(String mood) {
  final known = canonicalOption('mood', mood);
  return catalogueMoodOptions.contains(known) &&
      !neverSharedMoods.contains(known);
}

/// Nor the person's own tags, which are private like notes.
bool _mayShareSymptom(String symptom) =>
    !isCustomTag(symptom) &&
    !neverSharedSymptoms.contains(canonicalOption('symptoms', symptom));

/// The range moves on as days pass without a period, so the one first given is
/// what counts.
bool _rangeOver(CyclePrediction p, DateTime today) =>
    p.originalPeriodLatest != null
    ? p.isBeyondRange(today)
    : today.isAfter(partnerPeriodRange(p).$2);

/// The first day of "Before the period": the days in which some people have PMS,
/// counted back from the estimate and never from ovulation.
DateTime _beforeFrom(CyclePrediction p) =>
    p.pmsWindowStart ?? addCalendarDays(p.nextPeriodStart, -5);

PartnerPart _partOn(CyclePrediction p, DateTime today) =>
    p.currentPhase == CyclePhase.menstrual
    ? PartnerPart.period
    : today.isBefore(_beforeFrom(p))
    ? PartnerPart.between
    : PartnerPart.before;

/// The part in effect today, then each later one that starts by [until].
List<PartStart> _partStarts(
  CyclePrediction p,
  PartnerPart now,
  DateTime today,
  DateTime until,
) {
  final periodOver = addCalendarDays(
    today,
    1 - p.cycleDay + p.averagePeriodLength,
  );
  return [
    PartStart(now, today),
    for (final next in [
      if (now == PartnerPart.period) PartStart(PartnerPart.between, periodOver),
      if (now != PartnerPart.before)
        PartStart(PartnerPart.before, _beforeFrom(p)),
    ])
      if (next.start.isAfter(today) && !next.start.isAfter(until)) next,
  ];
}

/// The last day the other phone may advance the cycle by itself. With the
/// period estimate shared, that is the day before a period could start: after
/// that only the owner knows. Without it, a fixed week, so that the date does
/// not give the estimate away.
DateTime _knownUntil(
  DateTime today,
  (DateTime, DateTime)? range, {
  required bool wholeCycle,
}) {
  if (range == null || !wholeCycle) {
    return addCalendarDays(today, _phaseHorizonDays);
  }
  final last = addCalendarDays(range.$1, -1);
  return last.isBefore(today) ? today : last;
}

/// The phase in effect today, then each later one that starts by [until].
List<PhaseStart> _phaseStarts(
  CyclePrediction p,
  DateTime today,
  DateTime until,
) => [
  PhaseStart(p.currentPhase, today),
  for (final s in CyclePhaseModel.fromPrediction(p, today: today).segments)
    if (s.start.isAfter(today) && !s.start.isAfter(until))
      PhaseStart(s.phase, s.start),
];

/// Recorded periods that start inside [window], newest first, capped at
/// [maxSharedPeriods]. Today-only shares none. Future-dated starts are never
/// shared (they are not records yet).
List<SharedPeriod> sharedPeriodsWithin(
  List<CycleEvent> periods,
  PartnerHistoryWindow window,
  DateTime now,
) {
  final cutoff = window.cutoff(now);
  if (cutoff == null) return const [];
  final today = calendarDay(now);
  final chosen = [
    for (final e in periods)
      if (!calendarDay(e.startDate).isBefore(cutoff) &&
          !calendarDay(e.startDate).isAfter(today))
        SharedPeriod(
          calendarDay(e.startDate),
          e.endDate == null || calendarDay(e.endDate!).isAfter(today)
              ? null
              : calendarDay(e.endDate!),
        ),
  ]..sort((a, b) => b.start.compareTo(a.start));
  return chosen.take(maxSharedPeriods).toList();
}

/// The days the next period is likely to start in.
///
/// The prediction's own range where it has one. Otherwise the person's recorded
/// variation held between 1 and 5 days, or 3 days with under three cycles.
(DateTime, DateTime) partnerPeriodRange(CyclePrediction p) {
  if (p.hasRange && p.nextPeriodEarliest != null) {
    return (calendarDay(p.periodRangeStart), calendarDay(p.periodRangeEnd));
  }
  final spread = partnerRangeSpread(p.cyclesTracked, p.cycleLengthVariation);
  return (
    addCalendarDays(p.nextPeriodStart, -spread),
    addCalendarDays(p.nextPeriodStart, spread),
  );
}

/// Days either side of the estimate: see [partnerPeriodRange].
int partnerRangeSpread(int cyclesTracked, double variation) =>
    cyclesTracked < 3 ? 3 : variation.round().clamp(1, 5);
