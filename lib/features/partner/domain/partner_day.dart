import 'package:intl/intl.dart';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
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
  });

  factory PartnerDay.of(PartnerSnapshot s, DateTime today) {
    final age = calendarDaysBetween(s.day, today);
    // A phone east of the owner's may still be on the day before.
    if (age <= 0) {
      return PartnerDay._(
        isSnapshotDay: true,
        waiting: false,
        cycleDay: s.cycleDay,
        phase: s.phase == null ? null : CyclePhase.fromLabel(s.phase),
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
    return PartnerDay._(
      isSnapshotDay: false,
      waiting: false,
      cycleDay: s.cycleDay == null ? null : s.cycleDay! + age,
      phase: phase,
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
  final CyclePhase? phase;
}

/// The next period in words, or null when it is not shared.
class PartnerPeriodOutlook {
  const PartnerPeriodOutlook(this.headline, this.dates, this.detail);
  final String headline;
  final String dates;
  final String detail;

  static PartnerPeriodOutlook? of(PartnerSnapshot s, DateTime today) {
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
    final headline = to < 0
        ? 'Past the estimated dates'
        : from <= 0
        ? (to == 0 ? 'Could start today' : 'Could start any day now')
        : from == to
        ? (from == 1 ? 'Estimated for tomorrow' : 'In about ${days(from)}')
        : 'In $from to ${days(to)}';
    return PartnerPeriodOutlook(
      headline,
      dates,
      to < 0
          ? 'Cycles vary, and estimates are often a few days out.'
          : 'An estimate from past cycles.',
    );
  }
}
