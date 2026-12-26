import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_phase_model.dart';
import '../../tracking/domain/life_stage.dart';
import '../../tracking/domain/logging_catalog.dart';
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
  final p = cycling ? prediction : null;
  // The owner's screens give no date when the cycles vary too much to
  // estimate, and name no phase or fertile days once the period is late. The
  // partner sees no more than that: only the cycle day stays.
  final timed = p != null && !p.isTimingUnknown ? p : null;
  final lateCycle = timed != null && timed.isLate;
  final estimate = policy.period ? timed : null;
  final fertility = policy.fertility && !lateCycle ? timed : null;

  final range = estimate == null ? null : partnerPeriodRange(estimate);
  final shareRange = options.shareNextPeriod && range != null;
  final late = estimate != null && estimate.isLate;

  final cycleStart = p == null ? null : addCalendarDays(today, 1 - p.cycleDay);
  final phases =
      options.sharePhase && policy.phases && timed != null && !lateCycle;
  final knownUntil = options.sharePhase && p != null
      ? _knownUntil(today, range, wholeCycle: options.shareNextPeriod)
      : null;

  return PartnerSnapshot(
    createdAt: now,
    expiresAt: now.add(lifetime),
    day: today,
    ownerName: ownerName.trim().isEmpty ? null : ownerName.trim(),
    phase: phases ? timed.currentPhase.label : null,
    cycleDay: options.sharePhase && p != null ? p.cycleDay : null,
    cycleStart: options.sharePhase ? cycleStart : null,
    phaseStarts: phases ? _phaseStarts(timed, today, knownUntil!) : null,
    knownUntil: knownUntil,
    nextPeriod: shareRange ? estimate!.nextPeriodStart : null,
    daysLate: shareRange && late && policy.late ? estimate.daysLate : null,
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
    fertileStart: options.shareFertileWindow
        ? fertility?.fertileWindowStart
        : null,
    fertileEnd: options.shareFertileWindow ? fertility?.fertileWindowEnd : null,
    ovulation: options.shareOvulation ? fertility?.ovulationDate : null,
    pmsStart: options.sharePms ? estimate?.pmsWindowStart : null,
    pmsEnd: options.sharePms ? estimate?.pmsWindowEnd : null,
    // Every mood of the day travels in the one mood field, as it always has.
    mood: options.shareMood && log != null && log.moods.isNotEmpty
        ? log.moods.join(', ')
        : null,
    // The person's own tags are private, like notes: never shared.
    symptoms: switch ([
      if (options.shareSymptoms)
        for (final symptom in log?.symptoms ?? const <String>[])
          if (!isCustomTag(symptom)) symptom,
    ]) {
      final shown when shown.isNotEmpty => shown,
      _ => null,
    },
    painLevel: options.sharePain && log != null ? log.painLevel : null,
    supportTip: !options.shareSupportTip
        ? null
        : phases
        ? supportTipFor(timed.currentPhase)
        : partnerTipsFor(null).first.text,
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
