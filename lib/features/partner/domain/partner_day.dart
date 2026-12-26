import 'package:intl/intl.dart';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'partner_help.dart';
import 'partner_share_code.dart';

/// What a snapshot says about one particular day.
///
/// The cycle day and phase are worked out again each day from the shared dates,
/// and marked as estimates once the day has moved on. Feelings are never
/// carried forward: they belong to the day they were logged.
class PartnerDay {
  const PartnerDay._({
    required this.isSnapshotDay,
    required this.waiting,
    this.cycleDay,
    this.phase,
    this.part,
    this.noEstimate = false,
  });

  factory PartnerDay.of(PartnerSnapshot snapshot, DateTime today) {
    final s = snapshot.asOf(today);
    final age = calendarDaysBetween(s.day, today);
    // A phone east of the owner's may still be on the day before.
    if (age <= 0) {
      return PartnerDay._(
        isSnapshotDay: true,
        waiting: false,
        cycleDay: s.cycleDay,
        phase: s.phase == null ? null : CyclePhase.fromLabel(s.phase),
        part: s.part,
        noEstimate: s.noEstimate,
      );
    }
    if (s.noEstimate) {
      return const PartnerDay._(
        isSnapshotDay: false,
        waiting: false,
        noEstimate: true,
      );
    }
    final shared = s.cycleDay != null || s.phase != null;
    final until = s.knownUntil ?? _legacyUntil(s);
    if (!shared || until == null || calendarDaysBetween(today, until) < 0) {
      return PartnerDay._(isSnapshotDay: false, waiting: shared);
    }
    CyclePhase? phase;
    for (final p in s.phaseStarts ?? const <PhaseStart>[]) {
      if (calendarDaysBetween(p.start, today) >= 0) phase = p.phase;
    }
    PartnerPart? part;
    for (final p in s.partStarts ?? const <PartStart>[]) {
      if (calendarDaysBetween(p.start, today) >= 0) part = p.part;
    }
    return PartnerDay._(
      isSnapshotDay: false,
      waiting: false,
      cycleDay: s.cycleDay == null ? null : s.cycleDay! + age,
      phase: part == PartnerPart.period ? CyclePhase.menstrual : phase,
      part: part,
    );
  }

  /// Codes from before 3.0 say nothing about later phases, only about dates.
  static DateTime? _legacyUntil(PartnerSnapshot s) {
    final next = s.nextPeriodEarliest ?? s.nextPeriod;
    return next == null ? null : addCalendarDays(next, -1);
  }

  /// Whether this is still the day the owner's phone last wrote about.
  final bool isSnapshotDay;

  /// The cycle was shared, but too much time has passed to say where it is.
  final bool waiting;
  final int? cycleDay;

  /// Set only while a fertility estimate is shared, except that a period is
  /// always [CyclePhase.menstrual].
  final CyclePhase? phase;

  /// Where the cycle is without anything about ovulation. Null when [phase]
  /// says it, and from versions before 3.2.
  final PartnerPart? part;

  /// Something about the cycle is shared and there is nothing to say today.
  final bool noEstimate;

  static const noEstimateText = 'No estimate right now';

  /// The largest line about the cycle, or null when nothing of it is shared.
  /// An update that has aged is never called late or waited for.
  String? get title => noEstimate
      ? noEstimateText
      : part?.label ??
            (phase == CyclePhase.menstrual
                ? PartnerPart.period.label
                : phase != null
                ? '${phase!.label} phase'
                : waiting
                ? 'No update right now'
                : cycleDay == null
                ? null
                : 'Cycle day $cycleDay');

  /// What these days are, for somebody who never tracked a cycle.
  String? get meaning => part != null
      ? partMeaningFor(part!)
      : phase == null
      ? null
      : phaseMeaningFor(phase!);

  /// General ideas that fit the day.
  List<PartnerTip> get tips =>
      part != null ? partnerTipsForPart(part) : partnerTipsFor(phase);

  /// The phase whose colours fit the day. Only for colour.
  CyclePhase get colours => switch (part) {
    PartnerPart.period => CyclePhase.menstrual,
    PartnerPart.before => CyclePhase.luteal,
    PartnerPart.between => CyclePhase.follicular,
    null => phase ?? CyclePhase.follicular,
  };
}

/// The next period in words, or null when it is not shared or the estimated days
/// are over. It is never called late or past: see [PartnerDay.noEstimate].
class PartnerPeriodOutlook {
  const PartnerPeriodOutlook(this.headline, this.dates, this.detail);
  final String headline;
  final String dates;
  final String detail;

  static PartnerPeriodOutlook? of(PartnerSnapshot snapshot, DateTime today) {
    final s = snapshot.asOf(today);
    final centre = s.nextPeriod;
    if (centre == null) return null;
    final first = s.nextPeriodEarliest ?? centre;
    final last = s.nextPeriodLatest ?? centre;
    final from = calendarDaysBetween(today, first);
    final to = calendarDaysBetween(today, last);
    final f = DateFormat('d MMM');
    final dates = from == to
        ? f.format(first)
        : '${f.format(first)} to ${f.format(last)}';
    String days(int n) => n == 1 ? '1 day' : '$n days';
    final headline = from <= 0
        ? (to == 0 ? 'Could start today' : 'Could start any day now')
        : from == to
        ? (from == 1 ? 'Estimated for tomorrow' : 'In about ${days(from)}')
        : 'In $from to ${days(to)}';
    return PartnerPeriodOutlook(
      headline,
      dates,
      'An estimate from past cycles.',
    );
  }
}
