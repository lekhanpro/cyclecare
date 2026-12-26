import 'dart:math' as math;

import '../../../core/utils/date_helpers.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';

export '../../../core/utils/calendar_day.dart'
    show addCalendarDays, calendarDaysBetween;

// ─────────────────────────────────────────────────────────────────────────────
// Cycle deviations
//
// Record-based checks. Four are modelled on the cycle-deviation notices in
// Apple Health (irregular cycles, infrequent periods, prolonged periods and
// persistent spotting); frequent cycles and a long current gap are added.
// Pure functions over recorded periods and daily logs.
//
// Apple's thresholds are set high so that a notice is rarely wrong. Between
// them and the usual range there is a middle result, "worth noting", from the
// FIGO 2018 ranges (Munro et al., also quoted in the app's articles): cycles
// of 24 to 38 days
// that vary by up to 7 days, or 9 at ages 18 to 25 and 42 to 45, and bleeding
// for up to 8 days. For the first years after a first period ACOG Committee
// Opinion 651 (PubMed 26595586) gives 21 to 45 days, and calls 90 days without
// a period abnormal even once.
//
// Rules applied throughout:
//  • A result describes the person's records. It never names a cause, never
//    diagnoses, and always offers talking to a clinician if they are concerned.
//  • "Not enough records to check" ([DeviationStatus.insufficientData]) is a
//    separate state from "checked, nothing found" ([DeviationStatus.notDetected]).
//    Missing data is never read as an absence.
//  • Cycles the person excluded from predictions are not used as evidence.
//  • Callers can pause every check (pregnancy, breastfeeding, hormonal
//    contraception) with [DeviationSuppression]; a paused check reports
//    [DeviationStatus.suppressed] and offers no notice.
// ─────────────────────────────────────────────────────────────────────────────

/// The four checks, in display order.
enum CycleDeviationKind {
  irregularCycles,
  infrequentPeriods,
  prolongedPeriods,
  persistentSpotting,
  frequentCycles,
  longGap;

  String get label => switch (this) {
    CycleDeviationKind.irregularCycles => 'Irregular cycles',
    CycleDeviationKind.infrequentPeriods => 'Infrequent periods',
    CycleDeviationKind.prolongedPeriods => 'Prolonged periods',
    CycleDeviationKind.persistentSpotting => 'Persistent spotting',
    CycleDeviationKind.frequentCycles => 'Frequent periods',
    CycleDeviationKind.longGap => 'Time since last period',
  };
}

enum DeviationStatus {
  /// The pattern was found in the records.
  detected,

  /// Outside the range usually described, below the level of [detected].
  /// Often harmless, worth mentioning at an appointment.
  worthNoting,

  /// Checked with enough records, and the pattern was not found.
  notDetected,

  /// Not enough records to run the check. Not a finding either way.
  insufficientData,

  /// The caller paused the check (see [DeviationSuppression]).
  suppressed,
}

/// Contexts in which cycle-deviation checks should be paused, because bleeding
/// patterns are expected to differ.
enum DeviationSuppression {
  none,
  pregnancy,
  breastfeeding,
  postpartum,
  hormonalContraception;

  /// Plain-language reason shown instead of a result.
  String get explanation => switch (this) {
    DeviationSuppression.none => '',
    DeviationSuppression.pregnancy =>
      'Cycle checks are paused while pregnancy mode is on.',
    DeviationSuppression.breastfeeding =>
      'Cycle checks are paused while you are breastfeeding.',
    DeviationSuppression.postpartum =>
      'Cycle checks are paused until your periods return.',
    DeviationSuppression.hormonalContraception =>
      'Cycle checks are paused while a hormonal contraception method is '
          'selected, because it can change bleeding patterns.',
  };
}

/// Thresholds, exposed so screens and tests can quote the same numbers.
abstract final class DeviationThresholds {
  /// Completed cycles needed for the irregular-cycles check.
  static const int irregularCycles = 6;

  /// Shortest-to-longest spread, in days, that counts as irregular.
  static const int irregularSpreadDays = 17;

  /// Spread that is more than usually described as regular, by age.
  static int notableSpreadDays(int? age) =>
      age != null && (age <= 25 || age >= 42) ? 9 : 7;

  /// The usual cycle length, first and last day: FIGO's 24 to 38, or 21 to 45
  /// in the first years of periods. The one range any screen may quote.
  static (int, int) usualCycleDays(int? age) =>
      age != null && age < teenAge ? (21, 45) : (24, 38);

  /// Bleeding longer than this, once, is worth noting.
  static const int notablePeriodDays = 8;

  /// Shortest usual cycle. The app uses the lower of the FIGO (24) and
  /// adolescent (21) limits, as its articles do.
  static const int shortCycleDays = 21;
  static const int shortCyclesNeeded = 2;

  /// Days without a period worth checking at any age.
  static const int longGapDays = 90;

  /// First years of periods, when wide variation is expected.
  static const int teenAge = 18;

  /// Look-back window for infrequent and prolonged periods, in months.
  static const int windowMonths = 6;

  /// Period starts within the window at or below which periods are infrequent.
  static const int infrequentMaxStarts = 2;

  /// Inclusive period length, in days, that counts as prolonged.
  static const int prolongedPeriodDays = 10;

  /// Prolonged periods within the window needed for a finding.
  static const int prolongedPeriodsNeeded = 2;

  /// Recent cycles examined for spotting.
  static const int spottingCycles = 6;

  /// Cycles with spotting outside the period needed for a finding.
  static const int spottingCyclesNeeded = 2;

  /// Days from an open-ended period start (no end recorded) treated as
  /// possibly still the period. Periods commonly last up to about a week, so
  /// spotting in this span is not counted as "between periods".
  static const int openPeriodAllowanceDays = 7;
}

// ── Evidence ─────────────────────────────────────────────────────────────────

/// The numbers behind a result, so a screen can explain itself.
sealed class DeviationEvidence {
  const DeviationEvidence();
}

final class IrregularCyclesEvidence extends DeviationEvidence {
  const IrregularCyclesEvidence({
    required this.cycleLengths,
    required this.excludedOrSkippedCycles,
  });

  /// Lengths of the cycles checked, most recent first. At most
  /// [DeviationThresholds.irregularCycles] entries.
  final List<int> cycleLengths;

  /// Completed cycles not used because the person excluded them from
  /// predictions. Unusually short or long cycles are kept: they are exactly
  /// what this check looks for.
  final int excludedOrSkippedCycles;

  int get cyclesChecked => cycleLengths.length;
  int get cyclesRequired => DeviationThresholds.irregularCycles;
  int? get shortestDays => cycleLengths.isEmpty
      ? null
      : cycleLengths.reduce((a, b) => a < b ? a : b);
  int? get longestDays => cycleLengths.isEmpty
      ? null
      : cycleLengths.reduce((a, b) => a > b ? a : b);

  /// Longest minus shortest, in days.
  int? get spreadDays =>
      cycleLengths.isEmpty ? null : longestDays! - shortestDays!;
}

final class InfrequentPeriodsEvidence extends DeviationEvidence {
  const InfrequentPeriodsEvidence({
    required this.windowStart,
    required this.windowEnd,
    required this.periodStarts,
    required this.historyStart,
    required this.logsInWindow,
    required this.excludedCycleInWindow,
  });

  final DateTime windowStart;
  final DateTime windowEnd;

  /// Recorded period starts within the window.
  final int periodStarts;

  /// Earliest recorded period start, or null with no periods.
  final DateTime? historyStart;

  /// Days with a daily log within the window.
  final int logsInWindow;

  /// True when a cycle overlapping the window is excluded from predictions.
  final bool excludedCycleInWindow;
}

final class ProlongedPeriodsEvidence extends DeviationEvidence {
  const ProlongedPeriodsEvidence({
    required this.windowStart,
    required this.windowEnd,
    required this.prolongedPeriods,
    required this.measuredPeriods,
    required this.unmeasuredPeriods,
    required this.excludedPeriods,
    this.longestPeriodDays,
  });

  final DateTime windowStart;
  final DateTime windowEnd;

  /// Measured periods lasting [DeviationThresholds.prolongedPeriodDays] days
  /// or more (inclusive of start and end day).
  final int prolongedPeriods;

  /// Periods in the window with a recorded end on or before today.
  final int measuredPeriods;

  /// Periods in the window without a recorded (or with a future) end date.
  final int unmeasuredPeriods;

  /// Periods in the window excluded from predictions; never counted.
  final int excludedPeriods;

  /// Longest measured period, inclusive days.
  final int? longestPeriodDays;
}

final class PersistentSpottingEvidence extends DeviationEvidence {
  const PersistentSpottingEvidence({
    required this.cyclesWithSpotting,
    required this.cyclesChecked,
    required this.cyclesWithLogs,
    required this.spottingDays,
    required this.excludedCycles,
  });

  /// Cycles with spotting logged outside the recorded period.
  final int cyclesWithSpotting;

  /// Recent cycles examined (excluded ones not counted).
  final int cyclesChecked;

  /// Examined cycles with at least one daily log outside the period. Only
  /// these can show whether spotting happened.
  final int cyclesWithLogs;

  /// Days with spotting outside the period, across the examined cycles.
  final int spottingDays;

  /// Recent cycles skipped because they are excluded from predictions.
  final int excludedCycles;
}

final class FrequentCyclesEvidence extends DeviationEvidence {
  const FrequentCyclesEvidence({
    required this.cyclesChecked,
    required this.shortCycles,
  });

  final int cyclesChecked;

  /// Lengths under [DeviationThresholds.shortCycleDays], newest first.
  final List<int> shortCycles;
}

final class LongGapEvidence extends DeviationEvidence {
  const LongGapEvidence({
    required this.daysSinceStart,
    required this.usualLongest,
  });

  /// Days since the last recorded start. Null with no periods.
  final int? daysSinceStart;

  /// The longest cycle usual for this person, or null without enough history.
  final int? usualLongest;
}

// ── Results ──────────────────────────────────────────────────────────────────

class CycleDeviationResult {
  const CycleDeviationResult({
    required this.kind,
    required this.status,
    required this.title,
    required this.body,
    this.evidence,
  });

  final CycleDeviationKind kind;
  final DeviationStatus status;

  /// Short heading. Non-diagnostic.
  final String title;

  /// Plain-language explanation. For a finding it states the recorded
  /// numbers, says it is not a diagnosis, and suggests a clinician if the
  /// person is concerned.
  final String body;

  /// Null only when [status] is [DeviationStatus.suppressed].
  final DeviationEvidence? evidence;

  bool get isDetected => status == DeviationStatus.detected;
  bool get isWorthNoting => status == DeviationStatus.worthNoting;
}

class CycleDeviationReport {
  const CycleDeviationReport({
    required this.results,
    required this.suppression,
    required this.referenceDate,
  });

  /// One result per [CycleDeviationKind], in enum order.
  final List<CycleDeviationResult> results;
  final DeviationSuppression suppression;
  final DateTime referenceDate;

  bool get isSuppressed => suppression != DeviationSuppression.none;

  List<CycleDeviationResult> get detected =>
      results.where((result) => result.isDetected).toList();

  /// Results between "found" and "usual".
  List<CycleDeviationResult> get worthNoting =>
      results.where((result) => result.isWorthNoting).toList();

  bool get hasFindings => results.any((result) => result.isDetected);

  CycleDeviationResult of(CycleDeviationKind kind) =>
      results.firstWhere((result) => result.kind == kind);
}

/// Shared closing sentence for every finding.
const String deviationCareNote =
    'This describes your records and is not a diagnosis. If you are '
    'concerned, or this is a change for you, consider talking to a clinician.';

/// Closing sentence for a [DeviationStatus.worthNoting] result.
const String deviationNoteCare =
    'It is often harmless, but worth mentioning at an appointment, sooner if '
    'it is new for you.';

/// Runs every check against records up to [referenceDate] (default:
/// today). Records dated after [referenceDate] are ignored.
CycleDeviationReport detectCycleDeviations({
  required List<CycleEvent> periods,
  List<DailyLog> logs = const [],
  DateTime? referenceDate,
  DeviationSuppression suppression = DeviationSuppression.none,
  int? age,
}) {
  final today = dateOnly(referenceDate ?? DateTime.now());
  if (suppression != DeviationSuppression.none) {
    return CycleDeviationReport(
      suppression: suppression,
      referenceDate: today,
      results: [
        for (final kind in CycleDeviationKind.values)
          CycleDeviationResult(
            kind: kind,
            status: DeviationStatus.suppressed,
            title: kind.label,
            body: suppression.explanation,
          ),
      ],
    );
  }
  final samples = CycleSamples(periods, through: today);
  final pastLogs = [
    for (final log in logs)
      if (!dateOnly(log.date).isAfter(today)) log,
  ];
  return CycleDeviationReport(
    suppression: suppression,
    referenceDate: today,
    results: [
      checkIrregularCycles(samples, age: age),
      checkInfrequentPeriods(samples, pastLogs, today),
      checkProlongedPeriods(samples, today),
      checkPersistentSpotting(samples, pastLogs, today),
      checkFrequentCycles(samples),
      checkLongGap(samples, today),
    ],
  );
}

/// The date [months] calendar months before [day], clamped to month end.
DateTime monthsBefore(DateTime day, int months) {
  var year = day.year;
  var month = day.month - months;
  while (month < 1) {
    month += 12;
    year--;
  }
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day.day > lastDay ? lastDay : day.day);
}

String _plural(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : (many ?? '${one}s')}';

// ── Irregular cycles ─────────────────────────────────────────────────────────

CycleDeviationResult checkIrregularCycles(CycleSamples samples, {int? age}) {
  const kind = CycleDeviationKind.irregularCycles;
  const needed = DeviationThresholds.irregularCycles;
  final completed = samples.completed; // newest first
  // Only the person's exclusions are honoured here. The 15–90 day learning
  // range used by forecasts is deliberately not applied: a very short or very
  // long cycle is evidence of variation, not noise to drop.
  final used = [
    for (final sample in completed)
      if (!sample.event.excludeFromPredictions) sample,
  ];
  final recent = [
    for (final sample in used.take(needed))
      calendarDaysBetween(sample.event.startDate, sample.nextEvent.startDate),
  ];
  final evidence = IrregularCyclesEvidence(
    cycleLengths: List.unmodifiable(recent),
    excludedOrSkippedCycles: completed.length - used.length,
  );
  if (recent.length < needed) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.insufficientData,
      title: 'Not enough cycles yet',
      body:
          'Checking cycle variation needs $needed completed cycles. '
          'You have ${recent.length} that can be used so far.',
      evidence: evidence,
    );
  }
  final spread = evidence.spreadDays!;
  final range = '${evidence.shortestDays} to ${evidence.longestDays} days';
  // Cycles settle over the first years of periods, so a teenager is told what
  // is usual at that age instead.
  final teen = age != null && age < DeviationThresholds.teenAge;
  if (teen) {
    final outside = recent.any((days) => days < 21 || days > 45);
    return CycleDeviationResult(
      kind: kind,
      status: outside
          ? DeviationStatus.worthNoting
          : DeviationStatus.notDetected,
      title: outside
          ? 'Some cycles were outside 21 to 45 days'
          : 'Within the usual range for your age',
      body:
          'Your last $needed recorded cycles ranged from $range. In the '
          'first years of periods, 21 to 45 days is usual.'
          '${outside ? ' $deviationNoteCare' : ''}',
      evidence: evidence,
    );
  }
  if (spread >= DeviationThresholds.irregularSpreadDays) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.detected,
      title: 'Your cycle lengths varied a lot',
      body:
          'Your last $needed recorded cycles ranged from '
          '${evidence.shortestDays} to ${evidence.longestDays} days, a '
          'difference of $spread days. Cycle length can vary for many '
          'reasons. $deviationCareNote',
      evidence: evidence,
    );
  }
  final usual = DeviationThresholds.notableSpreadDays(age);
  if (spread > usual) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.worthNoting,
      title: 'Your cycle lengths varied',
      body:
          'Your last $needed recorded cycles ranged from $range, a '
          'difference of $spread days. Up to $usual days is usually described '
          'as regular'
          '${age != null && age >= 42 ? ', and more variation is common in the years before menopause' : ''}. '
          '$deviationNoteCare',
      evidence: evidence,
    );
  }
  return CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.notDetected,
    title: 'Within the usual range',
    body:
        'Your last $needed recorded cycles ranged from $range. A difference '
        'of up to $usual days is usually described as regular.',
    evidence: evidence,
  );
}

// ── Infrequent periods ───────────────────────────────────────────────────────

CycleDeviationResult checkInfrequentPeriods(
  CycleSamples samples,
  List<DailyLog> logs,
  DateTime today,
) {
  const kind = CycleDeviationKind.infrequentPeriods;
  const months = DeviationThresholds.windowMonths;
  final windowStart = monthsBefore(today, months);
  final ordered = samples.ordered; // newest first
  bool inWindow(DateTime day) =>
      !dateOnly(day).isBefore(windowStart) && !dateOnly(day).isAfter(today);

  final starts = ordered.where((e) => inWindow(e.startDate)).length;
  final historyStart = ordered.isEmpty
      ? null
      : dateOnly(ordered.last.startDate);
  final logDays = {
    for (final log in logs)
      if (inWindow(log.date)) dateOnly(log.date),
  }.length;

  // Cycles overlapping the window: each runs from its start to the day before
  // the next (newer) start, the newest one up to today.
  var excludedInWindow = false;
  for (var i = 0; i < ordered.length; i++) {
    final start = dateOnly(ordered[i].startDate);
    final end = i == 0
        ? today
        : addCalendarDays(dateOnly(ordered[i - 1].startDate), -1);
    final overlaps = !start.isAfter(today) && !end.isBefore(windowStart);
    if (overlaps && ordered[i].excludeFromPredictions) {
      excludedInWindow = true;
      break;
    }
  }

  final evidence = InfrequentPeriodsEvidence(
    windowStart: windowStart,
    windowEnd: today,
    periodStarts: starts,
    historyStart: historyStart,
    logsInWindow: logDays,
    excludedCycleInWindow: excludedInWindow,
  );
  CycleDeviationResult insufficient(String body) => CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.insufficientData,
    title: 'Not enough history yet',
    body: body,
    evidence: evidence,
  );

  if (historyStart == null || historyStart.isAfter(windowStart)) {
    return insufficient(
      'Checking how often periods come needs at least $months months of '
      'recorded periods.',
    );
  }
  if (excludedInWindow) {
    return insufficient(
      'A cycle in the last $months months is excluded from predictions, so '
      'this check is skipped for now.',
    );
  }
  if (starts == 0 && logDays == 0) {
    // Nothing recorded at all: the app may simply not have been used.
    return insufficient(
      'Nothing has been recorded in the last $months months, so this cannot '
      'be checked.',
    );
  }
  if (starts <= DeviationThresholds.infrequentMaxStarts) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.detected,
      title: 'Fewer periods recorded',
      body:
          'You have recorded ${_plural(starts, 'period start')} in the last '
          '$months months. If some periods were not logged, adding them will '
          'update this. Periods can come less often for many reasons. '
          '$deviationCareNote',
      evidence: evidence,
    );
  }
  return CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.notDetected,
    title: 'No infrequent periods found',
    body: 'You have recorded $starts period starts in the last $months months.',
    evidence: evidence,
  );
}

// ── Prolonged periods ────────────────────────────────────────────────────────

CycleDeviationResult checkProlongedPeriods(
  CycleSamples samples,
  DateTime today,
) {
  const kind = CycleDeviationKind.prolongedPeriods;
  const months = DeviationThresholds.windowMonths;
  const longDays = DeviationThresholds.prolongedPeriodDays;
  final windowStart = monthsBefore(today, months);

  var prolonged = 0;
  var measured = 0;
  var unmeasured = 0;
  var excluded = 0;
  int? longest;
  for (final event in samples.ordered) {
    final start = dateOnly(event.startDate);
    final rawEnd = event.endDate == null ? null : dateOnly(event.endDate!);
    final overlapEnd = rawEnd ?? start;
    if (start.isAfter(today) || overlapEnd.isBefore(windowStart)) continue;
    if (event.excludeFromPredictions) {
      excluded++;
      continue;
    }
    // A missing, future or inverted end is not a measurement.
    if (rawEnd == null || rawEnd.isAfter(today) || rawEnd.isBefore(start)) {
      unmeasured++;
      continue;
    }
    measured++;
    final days = calendarDaysBetween(start, rawEnd) + 1; // inclusive
    if (longest == null || days > longest) longest = days;
    if (days >= longDays) prolonged++;
  }
  final evidence = ProlongedPeriodsEvidence(
    windowStart: windowStart,
    windowEnd: today,
    prolongedPeriods: prolonged,
    measuredPeriods: measured,
    unmeasuredPeriods: unmeasured,
    excludedPeriods: excluded,
    longestPeriodDays: longest,
  );
  if (prolonged >= DeviationThresholds.prolongedPeriodsNeeded) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.detected,
      title: 'Some periods lasted $longDays days or more',
      body:
          '$prolonged of your recorded periods in the last $months months '
          'lasted $longDays days or longer (longest: $longest days). '
          '$deviationCareNote',
      evidence: evidence,
    );
  }
  if (longest != null && longest > DeviationThresholds.notablePeriodDays) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.worthNoting,
      title: 'A period lasted $longest days',
      body:
          'The longest period you recorded in the last $months months lasted '
          '$longest days. Up to ${DeviationThresholds.notablePeriodDays} days '
          'is usual. $deviationNoteCare',
      evidence: evidence,
    );
  }
  if (measured < DeviationThresholds.prolongedPeriodsNeeded) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.insufficientData,
      title: 'Not enough period end dates',
      body:
          'Checking period length needs at least '
          '${DeviationThresholds.prolongedPeriodsNeeded} periods with an end '
          'date in the last $months months. You have $measured.',
      evidence: evidence,
    );
  }
  return CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.notDetected,
    title: 'No prolonged periods found',
    body:
        'None of your $measured measured periods in the last $months months '
        'lasted $longDays days or more.',
    evidence: evidence,
  );
}

// ── Persistent spotting ──────────────────────────────────────────────────────

/// True when [log] records spotting, as a flow level or as a symptom tag.
bool logRecordsSpotting(DailyLog log) =>
    log.flow == FlowIntensity.spotting ||
    log.symptoms.any((s) => s.trim().toLowerCase() == 'spotting');

bool _hasBleeding(DailyLog? log) =>
    log?.flow != null && log!.flow != FlowIntensity.none;

CycleDeviationResult checkPersistentSpotting(
  CycleSamples samples,
  List<DailyLog> logs,
  DateTime today,
) {
  const kind = CycleDeviationKind.persistentSpotting;
  const examined = DeviationThresholds.spottingCycles;
  final byDay = <DateTime, List<DailyLog>>{};
  for (final log in logs) {
    byDay.putIfAbsent(dateOnly(log.date), () => []).add(log);
  }
  final ordered = samples.ordered; // newest first

  var checked = 0;
  var withLogs = 0;
  var withSpotting = 0;
  var spottingDays = 0;
  var excluded = 0;
  for (var i = 0; i < ordered.length && i < examined; i++) {
    final event = ordered[i];
    if (event.excludeFromPredictions) {
      excluded++;
      continue;
    }
    checked++;
    final start = dateOnly(event.startDate);
    final cycleEnd = i == 0
        ? today
        : addCalendarDays(dateOnly(ordered[i - 1].startDate), -1);
    final periodEnd = _periodEndFor(event, start, cycleEnd, byDay);

    var sawLog = false;
    var sawSpotting = false;
    for (
      var day = addCalendarDays(periodEnd, 1);
      !day.isAfter(cycleEnd);
      day = addCalendarDays(day, 1)
    ) {
      final dayLogs = byDay[day];
      if (dayLogs == null || dayLogs.isEmpty) continue;
      sawLog = true;
      if (dayLogs.any(logRecordsSpotting)) {
        sawSpotting = true;
        spottingDays++;
      }
    }
    if (sawLog) withLogs++;
    if (sawSpotting) withSpotting++;
  }
  final evidence = PersistentSpottingEvidence(
    cyclesWithSpotting: withSpotting,
    cyclesChecked: checked,
    cyclesWithLogs: withLogs,
    spottingDays: spottingDays,
    excludedCycles: excluded,
  );
  const needed = DeviationThresholds.spottingCyclesNeeded;
  if (withSpotting >= needed) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.detected,
      title: 'Spotting between periods',
      body:
          'You logged spotting outside your recorded period in '
          '$withSpotting of your last ${checked + excluded} cycles. Spotting '
          'can happen for many reasons. $deviationCareNote',
      evidence: evidence,
    );
  }
  if (withLogs < needed) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.insufficientData,
      title: 'Not enough daily logs yet',
      body:
          'Checking for spotting between periods needs daily logs outside '
          'your period in at least $needed cycles.',
      evidence: evidence,
    );
  }
  return CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.notDetected,
    title: 'No repeated spotting found',
    body:
        'No spotting was logged outside your period in at least $needed of '
        'your last ${checked + excluded} cycles.',
    evidence: evidence,
  );
}

/// Last day treated as part of the period that opens a cycle.
///
/// A recorded end is used as stored (capped to the cycle). Without one the
/// duration is unknown, so the period is assumed to run at least
/// [DeviationThresholds.openPeriodAllowanceDays] days, and further through any
/// unbroken run of logged bleeding.
DateTime _periodEndFor(
  CycleEvent event,
  DateTime start,
  DateTime cycleEnd,
  Map<DateTime, List<DailyLog>> byDay,
) {
  final recorded = event.endDate == null ? null : dateOnly(event.endDate!);
  DateTime end;
  if (recorded != null && !recorded.isBefore(start)) {
    end = recorded;
  } else {
    end = addCalendarDays(
      start,
      DeviationThresholds.openPeriodAllowanceDays - 1,
    );
    var next = addCalendarDays(end, 1);
    while (!next.isAfter(cycleEnd) &&
        (byDay[next]?.any(_hasBleeding) ?? false)) {
      end = next;
      next = addCalendarDays(next, 1);
    }
  }
  return end.isAfter(cycleEnd) ? cycleEnd : end;
}

// ── Frequent cycles ──────────────────────────────────────────────────────────

CycleDeviationResult checkFrequentCycles(CycleSamples samples) {
  const kind = CycleDeviationKind.frequentCycles;
  const limit = DeviationThresholds.shortCycleDays;
  const needed = DeviationThresholds.shortCyclesNeeded;
  final recent = [
    for (final sample in samples.completed)
      if (!sample.event.excludeFromPredictions) sample.length,
  ].take(DeviationThresholds.irregularCycles).toList();
  final short = [
    for (final days in recent)
      if (days < limit) days,
  ];
  final evidence = FrequentCyclesEvidence(
    cyclesChecked: recent.length,
    shortCycles: List.unmodifiable(short),
  );
  if (recent.length < needed) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.insufficientData,
      title: 'Not enough cycles yet',
      body: 'Checking for frequent periods needs $needed completed cycles.',
      evidence: evidence,
    );
  }
  if (short.length >= needed) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.worthNoting,
      title: 'Periods close together',
      body:
          '${short.length} of your last ${recent.length} recorded cycles '
          'were shorter than $limit days. If some of that bleeding was not a '
          'period, you can change it in the calendar. $deviationNoteCare',
      evidence: evidence,
    );
  }
  return CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.notDetected,
    title: 'Not closer together than usual',
    body: short.isEmpty
        ? 'None of your last ${recent.length} recorded cycles was shorter '
              'than $limit days.'
        : 'One of your last ${recent.length} recorded cycles was shorter than '
              '$limit days. A single short cycle is common.',
    evidence: evidence,
  );
}

// ── The current gap ──────────────────────────────────────────────────────────

/// Days since the last period, against this person's own cycles.
///
/// Someone whose cycles are always 55 days is not told so at day 46. The
/// 90-day limit applies to everyone.
CycleDeviationResult checkLongGap(CycleSamples samples, DateTime today) {
  const kind = CycleDeviationKind.longGap;
  final lengths = [
    for (final sample in samples.completed.take(12))
      if (!sample.event.excludeFromPredictions) sample.length,
  ];
  final usualLongest = lengths.length < 3
      ? null
      : (lengths..sort())[((lengths.length - 1) * 0.9).round()];
  final since = samples.ordered.isEmpty
      ? null
      : calendarDaysBetween(samples.ordered.first.startDate, today);
  final evidence = LongGapEvidence(
    daysSinceStart: since,
    usualLongest: usualLongest,
  );
  if (since == null) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.insufficientData,
      title: 'No periods recorded yet',
      body: 'This check starts once you record a period.',
      evidence: evidence,
    );
  }
  const ask = 'If you had one and did not log it, adding it will update this.';
  if (since >= DeviationThresholds.longGapDays) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.detected,
      title: 'No period recorded for $since days',
      body:
          '$ask If not, it is worth talking to a clinician, and taking a '
          'pregnancy test if you could be pregnant. A gap of 90 days or more '
          'can have many causes.',
      evidence: evidence,
    );
  }
  // A week past the person's own longer cycles, and never before day 46.
  final noticeAt = math.max(46, (usualLongest ?? 38) + 8);
  if (since >= noticeAt) {
    return CycleDeviationResult(
      kind: kind,
      status: DeviationStatus.worthNoting,
      title: 'Longer than your usual gap',
      body:
          'It has been $since days since your last recorded period started'
          '${usualLongest == null ? '' : '. Your cycles are usually up to $usualLongest days'}. '
          '$ask If you could be pregnant, a test can tell you.',
      evidence: evidence,
    );
  }
  return CycleDeviationResult(
    kind: kind,
    status: DeviationStatus.notDetected,
    title: 'Within your usual gap',
    body: 'Your last recorded period started $since days ago.',
    evidence: evidence,
  );
}
