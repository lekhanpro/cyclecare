import '../../../core/utils/calendar_day.dart';
import 'cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Editing recorded periods
//
// Every way of recording bleeding (the Home button, the calendar, painting
// days, the daily log) goes through [PeriodBook], so the same rules hold
// everywhere:
//  • One stretch of bleeding is one period. Tapping "period started" on day
//    two continues the period instead of opening a second cycle.
//  • Nothing is guessed into a record. Days the period usually lasts are
//    "expected" (see [ActivePeriod]) and are never stored.
//  • When it is unclear whether bleeding belongs to the last period, nothing
//    is saved and [PeriodOutcome.needsDecision] asks.
//  • Every edit can be undone.
// ─────────────────────────────────────────────────────────────────────────────

/// Two period starts closer than this are not two cycles without the person
/// saying so. The shortest ovulatory cycles reported are about 15 days
/// (Bull et al. 2019), so this only catches repeats of the same bleed.
const int kMinDaysBetweenStarts = 10;

/// Unrecorded days inside one stretch of bleeding that are still one period.
const int kPeriodGapDays = 2;

/// How long an open period is continued by another "started" tap.
const int kOpenPeriodDays = 7;

/// Bleeding logged at least this many days after the last start opens a new
/// period. Earlier bleeding can be mid-cycle, so the person is asked.
const int kNewPeriodAfterDays = 18;

enum PeriodOutcome {
  started,

  /// The day joined the period already in progress (or just ended).
  continued,

  /// The day came shortly before a recorded start, which moved to it.
  movedEarlier,
  ended,
  updated,
  removed,

  /// Nothing to do: it was recorded already.
  unchanged,

  /// Nothing saved. Ask whether this is the same period as
  /// [PeriodChange.nearby], then call again with a [PeriodDecision].
  needsDecision,

  /// Nothing saved: no recent period to end.
  noPeriodToEnd,

  /// Nothing saved: the day has not happened yet.
  inFuture,
}

/// The answer to [PeriodOutcome.needsDecision].
enum PeriodDecision { samePeriod, newPeriod }

/// What an edit did, and enough to take it back.
class PeriodChange {
  const PeriodChange({
    required this.outcome,
    this.before = const [],
    this.after = const [],
    this.period,
    this.nearby,
  });

  final PeriodOutcome outcome;

  /// Affected periods as they were. Empty for a new period.
  final List<CycleEvent> before;

  /// The same periods as they are now. Empty when one was removed.
  final List<CycleEvent> after;

  /// The period the edit was about, when it still exists.
  final CycleEvent? period;

  /// The period the day might belong to, for [PeriodOutcome.needsDecision].
  final CycleEvent? nearby;

  bool get changed => before.isNotEmpty || after.isNotEmpty;

  /// One short sentence for a toast.
  String get message => switch (outcome) {
    PeriodOutcome.started => 'Period start recorded',
    PeriodOutcome.continued => 'Added to your current period',
    PeriodOutcome.movedEarlier => 'Period start moved earlier',
    PeriodOutcome.ended => 'Period end recorded',
    PeriodOutcome.updated => 'Period updated',
    PeriodOutcome.removed => 'Period removed',
    PeriodOutcome.unchanged => 'Already recorded',
    PeriodOutcome.needsDecision =>
      'This is close to your last period. Nothing was changed.',
    PeriodOutcome.noPeriodToEnd => 'There is no recent period to end',
    PeriodOutcome.inFuture => 'That day has not happened yet',
  };
}

class PeriodEdit {
  const PeriodEdit(this.periods, this.change);

  /// Every period after the edit, newest first.
  final List<CycleEvent> periods;
  final PeriodChange change;
}

/// A period still going today, or one that ended today.
class ActivePeriod {
  const ActivePeriod({
    required this.event,
    required this.day,
    required this.usualLength,
    required this.endRecorded,
    required this.recordedToday,
    required this.expectedDays,
  });

  final CycleEvent event;

  /// "Period day N" for today.
  final int day;
  final int usualLength;

  /// The person said it ended (today).
  final bool endRecorded;

  /// Bleeding is recorded for today, not only expected.
  final bool recordedToday;

  /// Days up to the usual length that nobody has recorded. Draw these as an
  /// estimate. Never store them.
  final List<DateTime> expectedDays;

  /// Past the usual length with no end recorded: worth asking once.
  bool get askIfEnded => !endRecorded && day > usualLength;

  static ActivePeriod? of(
    List<CycleEvent> periods, {
    required DateTime today,
    required int usualLength,
  }) {
    CycleEvent? latest;
    for (final period in periods) {
      if (calendarDaysBetween(period.startDate, today) < 0) continue;
      if (latest == null || period.startDate.isAfter(latest.startDate)) {
        latest = period;
      }
    }
    if (latest == null) return null;
    final start = calendarDay(latest.startDate);
    final day = calendarDaysBetween(start, today) + 1;
    final ended = latest.endDate != null;
    final sinceRecorded = calendarDaysBetween(latest.lastRecordedDay, today);
    if (ended && sinceRecorded > 0) return null;
    // An open period fades out once it is well past its usual length and
    // nothing says it is still going.
    if (!ended && day > usualLength + kPeriodGapDays && sinceRecorded > 1) {
      return null;
    }
    return ActivePeriod(
      event: latest,
      day: day,
      usualLength: usualLength,
      endRecorded: ended,
      recordedToday: latest.covers(today),
      expectedDays: ended ? const [] : expectedDaysOf(latest, usualLength),
    );
  }

  /// Days after the last recorded one that [period] would run to at its usual
  /// length. Empty once an end is recorded.
  static List<DateTime> expectedDaysOf(CycleEvent period, int usualLength) {
    if (period.endDate != null) return const [];
    return calendarDayRange(
      addCalendarDays(period.lastRecordedDay, 1),
      addCalendarDays(period.startDate, usualLength - 1),
    ).toList();
  }
}

/// Something worth asking after a log was saved.
enum PeriodOfferKind {
  /// Bleeding was logged at a time that may or may not be a new period.
  start,

  /// "No bleeding" was logged on a day inside a recorded period.
  removeDay,
}

class PeriodOffer {
  const PeriodOffer(this.kind, this.date);
  final PeriodOfferKind kind;
  final DateTime date;
}

/// Period starts merged on load because they were one bleed recorded twice.
class PeriodMerge {
  const PeriodMerge({required this.kept, required this.originals});

  final CycleEvent kept;
  final List<CycleEvent> originals;

  Map<String, Object?> toJson() => {
    'kept': kept.toJson(),
    'originals': [for (final event in originals) event.toJson()],
  };

  factory PeriodMerge.fromJson(Map<String, Object?> json) => PeriodMerge(
    kept: CycleEvent.fromJson((json['kept'] as Map).cast<String, Object?>()),
    originals: [
      for (final event in json['originals'] as List)
        CycleEvent.fromJson((event as Map).cast<String, Object?>()),
    ],
  );
}

/// The recorded periods, and every rule for changing them. Pure.
class PeriodBook {
  PeriodBook(
    List<CycleEvent> periods, {
    required DateTime today,
    required this.newId,
  }) : today = calendarDay(today),
       _periods = [...periods]
         ..sort((a, b) => a.startDate.compareTo(b.startDate));

  /// Oldest first.
  final List<CycleEvent> _periods;
  final DateTime today;
  final String Function() newId;

  CycleEvent? periodOn(DateTime date) {
    for (final period in _periods) {
      if (period.covers(date)) return period;
    }
    return null;
  }

  CycleEvent? _lastBefore(DateTime day) => _periods
      .where((p) => calendarDaysBetween(p.startDate, day) > 0)
      .lastOrNull;

  CycleEvent? _firstAfter(DateTime day) => _periods
      .where((p) => calendarDaysBetween(day, p.startDate) > 0)
      .firstOrNull;

  PeriodEdit _none(PeriodOutcome outcome, {CycleEvent? period, CycleEvent? nearby}) =>
      PeriodEdit(
        _periods.reversed.toList(),
        PeriodChange(outcome: outcome, period: period, nearby: nearby),
      );

  PeriodEdit _apply(
    PeriodOutcome outcome, {
    List<CycleEvent> remove = const [],
    List<CycleEvent> add = const [],
    CycleEvent? period,
  }) {
    final removed = {for (final event in remove) event.id};
    final next = [
      for (final event in _periods)
        if (!removed.contains(event.id)) event,
      ...add,
    ]..sort((a, b) => b.startDate.compareTo(a.startDate));
    return PeriodEdit(
      next,
      PeriodChange(
        outcome: outcome,
        before: remove,
        after: add,
        period: period ?? add.firstOrNull,
      ),
    );
  }

  /// Records bleeding on [date] as a period start, or as part of the period
  /// it clearly belongs to.
  PeriodEdit start(
    DateTime date, {
    FlowIntensity flow = FlowIntensity.medium,
    PeriodDecision? decision,
  }) {
    final day = calendarDay(date);
    if (day.isAfter(today)) return _none(PeriodOutcome.inFuture);
    final covering = periodOn(day);
    if (covering != null) {
      return _none(PeriodOutcome.unchanged, period: covering);
    }

    if (decision != PeriodDecision.newPeriod) {
      final previous = _lastBefore(day);
      if (previous != null) {
        final sinceStart = calendarDaysBetween(previous.startDate, day);
        final missed =
            calendarDaysBetween(previous.lastRecordedDay, day) - 1;
        final near = missed <= kPeriodGapDays ||
            sinceStart < kMinDaysBetweenStarts;
        final clearlySame = missed <= kPeriodGapDays ||
            (previous.endDate == null && sinceStart <= kOpenPeriodDays);
        if (near &&
            (clearlySame || decision == PeriodDecision.samePeriod)) {
          return _reach(previous, day, PeriodOutcome.continued);
        }
        if (near) return _none(PeriodOutcome.needsDecision, nearby: previous);
      }
      final next = _firstAfter(day);
      if (next != null) {
        final before = calendarDaysBetween(day, next.startDate);
        if (before <= kOpenPeriodDays ||
            (before < kMinDaysBetweenStarts &&
                decision == PeriodDecision.samePeriod)) {
          final moved = next.copyWith(startDate: day);
          return _apply(PeriodOutcome.movedEarlier, remove: [next], add: [moved]);
        }
        if (before < kMinDaysBetweenStarts) {
          return _none(PeriodOutcome.needsDecision, nearby: next);
        }
      }
    }
    final event = CycleEvent(id: newId(), startDate: day, flow: flow);
    return _apply(PeriodOutcome.started, add: [event]);
  }

  /// Extends [period] so its last recorded day is [day], absorbing a period
  /// it now touches.
  PeriodEdit _reach(CycleEvent period, DateTime day, PeriodOutcome outcome) {
    // A recorded end stays an end only when the new last day is in the past.
    final ended = period.endDate != null && day.isBefore(today);
    var grown = period.copyWith(
      endDate: ended ? day : null,
      confirmedThrough: ended ? null : day,
    );
    final touched = [
      for (final other in _periods)
        if (other.id != period.id &&
            calendarDaysBetween(day, other.startDate) >= 0 &&
            calendarDaysBetween(day, other.startDate) <= 1)
          other,
    ];
    for (final other in touched) {
      grown = _merge(grown, other);
    }
    return _apply(outcome, remove: [period, ...touched], add: [grown]);
  }

  /// Records [date] as the last day of the period it falls in or follows.
  PeriodEdit end(DateTime date) {
    final day = calendarDay(date);
    if (day.isAfter(today)) return _none(PeriodOutcome.inFuture);
    final period = _periods
        .where((p) => calendarDaysBetween(p.startDate, day) >= 0)
        .lastOrNull;
    if (period == null || calendarDaysBetween(period.startDate, day) > 30) {
      return _none(PeriodOutcome.noPeriodToEnd);
    }
    if (period.endDate != null && calendarDay(period.endDate!) == day) {
      return _none(PeriodOutcome.unchanged, period: period);
    }
    final ended = period.copyWith(endDate: day, confirmedThrough: null);
    return _apply(PeriodOutcome.ended, remove: [period], add: [ended]);
  }

  /// Marks one day as a period day or not.
  ///
  /// Taking a day out of the middle ends the period the day before.
  PeriodEdit setDay(DateTime date, bool isPeriod, {PeriodDecision? decision}) {
    final day = calendarDay(date);
    if (isPeriod) return start(day, decision: decision);
    final period = periodOn(day);
    if (period == null) return _none(PeriodOutcome.unchanged);
    final first = calendarDay(period.startDate);
    final last = period.lastRecordedDay;
    if (first == last) {
      return _apply(PeriodOutcome.removed, remove: [period]);
    }
    final CycleEvent next;
    if (day == first) {
      next = period.copyWith(startDate: addCalendarDays(day, 1));
    } else {
      final before = addCalendarDays(day, -1);
      final open = period.endDate == null && day == last;
      next = period.copyWith(
        endDate: open ? null : before,
        confirmedThrough: open && before != first ? before : null,
      );
    }
    return _apply(PeriodOutcome.updated, remove: [period], add: [next]);
  }

  /// Applies a painting session to the periods recorded now: [added] days
  /// become period days and [removed] days stop being ones, between [from]
  /// and [to]. Every other day stays as it is stored, so a period recorded
  /// elsewhere while the session was open is kept.
  PeriodEdit paintDays({
    required Set<DateTime> added,
    required Set<DateTime> removed,
    DateTime? from,
    DateTime? to,
    PeriodDecision? decision,
  }) {
    final recorded = {
      for (final period in _periods)
        ...calendarDayRange(period.startDate, period.lastRecordedDay),
    };
    final target = {...recorded, for (final day in added) calendarDay(day)}
      ..removeAll({for (final day in removed) calendarDay(day)});
    return replaceDays(target, from: from, to: to, decision: decision);
  }

  /// Makes the recorded period days between [from] and [to] exactly [days],
  /// for painting on the calendar. Without bounds, [days] is the whole
  /// history. Runs of days become one period each, and a period keeps its
  /// flow, notes and exclusion as long as one of its days remains.
  PeriodEdit replaceDays(
    Set<DateTime> days, {
    DateTime? from,
    DateTime? to,
    PeriodDecision? decision,
  }) {
    final wanted = {for (final day in days) calendarDay(day)};
    if (wanted.any((day) => day.isAfter(today))) {
      return _none(PeriodOutcome.inFuture);
    }
    final low = from == null ? null : calendarDay(from);
    final high = to == null ? null : calendarDay(to);
    bool inRange(DateTime day) =>
        (low == null || !day.isBefore(low)) &&
        (high == null || !day.isAfter(high));

    final recorded = {
      for (final period in _periods)
        ...calendarDayRange(period.startDate, period.lastRecordedDay),
    };
    final target = {
      ...recorded.where((day) => !inRange(day)),
      ...wanted.where(inRange),
    };
    if (target.length == recorded.length && target.containsAll(recorded)) {
      return _none(PeriodOutcome.unchanged);
    }

    // A period none of whose days changed is left exactly as it is.
    final untouched = [
      for (final period in _periods)
        if (!target.contains(addCalendarDays(period.startDate, -1)) &&
            !target.contains(addCalendarDays(period.lastRecordedDay, 1)) &&
            calendarDayRange(
              period.startDate,
              period.lastRecordedDay,
            ).every(target.contains))
          period,
    ];
    for (final period in untouched) {
      target.removeAll(
        calendarDayRange(period.startDate, period.lastRecordedDay),
      );
    }
    final changed = [
      for (final period in _periods)
        if (!untouched.contains(period)) period,
    ];

    final runs = <(DateTime, DateTime)>[];
    for (final day in target.toList()..sort()) {
      if (runs.isNotEmpty) {
        final (first, last) = runs.last;
        final missed = calendarDaysBetween(last, day) - 1;
        final close = calendarDaysBetween(first, day) < kMinDaysBetweenStarts;
        if (missed <= kPeriodGapDays ||
            (close && decision == PeriodDecision.samePeriod)) {
          runs.last = (first, day);
          continue;
        }
      }
      runs.add((day, day));
    }

    if (decision == null) {
      // A new run right beside another period needs an answer, unless both
      // were already recorded that close.
      final starts = [
        for (final (first, _) in runs) (first, true),
        for (final period in untouched)
          (calendarDay(period.startDate), false),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      for (var i = 1; i < starts.length; i++) {
        final apart = calendarDaysBetween(starts[i - 1].$1, starts[i].$1);
        if (apart < kMinDaysBetweenStarts &&
            (starts[i].$2 || starts[i - 1].$2)) {
          return _none(
            PeriodOutcome.needsDecision,
            nearby: periodOn(starts[i - 1].$1) ?? periodOn(starts[i].$1),
          );
        }
      }
    }

    final used = <String>{};
    final next = <CycleEvent>[];
    for (final (first, last) in runs) {
      final overlapping = [
        for (final period in changed)
          if (!used.contains(period.id) &&
              !calendarDay(period.startDate).isAfter(last) &&
              !period.lastRecordedDay.isBefore(first))
            period,
      ];
      CycleEvent event;
      if (overlapping.isEmpty) {
        event = CycleEvent(id: newId(), startDate: first);
      } else {
        event = overlapping.reduce(_merge);
        used.addAll(overlapping.map((period) => period.id));
      }
      final wasEnd = overlapping.any(
        (p) => p.endDate != null && calendarDay(p.endDate!) == last,
      );
      // One painted day says when it started, not that it lasted a day; a run
      // reaching today may still be going.
      final ended = wasEnd || (first != last && last.isBefore(today));
      next.add(
        event.copyWith(
          startDate: first,
          endDate: ended ? last : null,
          confirmedThrough: !ended && first != last ? last : null,
        ),
      );
    }
    if (next.length == changed.length &&
        next.every((event) => changed.any((old) => _same(old, event)))) {
      // A single day taken out of the middle: still one period.
      return _none(PeriodOutcome.unchanged);
    }
    return _apply(
      next.isEmpty ? PeriodOutcome.removed : PeriodOutcome.updated,
      remove: changed,
      add: next,
    );
  }

  /// Saves an edited or newly entered period with explicit dates, joining any
  /// period it overlaps.
  PeriodEdit put(CycleEvent event) {
    final previous = _periods.where((p) => p.id == event.id).firstOrNull;
    final start = calendarDay(event.startDate);
    var end = event.endDate == null ? null : calendarDay(event.endDate!);
    if (end != null && end.isBefore(start)) end = start;
    final keptEnd =
        previous?.endDate != null && calendarDay(previous!.endDate!) == end;
    if (start.isAfter(today) || (end != null && end.isAfter(today) && !keptEnd)) {
      return _none(PeriodOutcome.inFuture);
    }
    final through = event.confirmedThrough;
    var saved = event.copyWith(
      startDate: start,
      endDate: end,
      confirmedThrough:
          end == null && through != null && calendarDay(through).isAfter(start)
          ? calendarDay(through)
          : null,
    );
    final joined = <CycleEvent>[];
    for (final other in _periods) {
      if (other.id == event.id) continue;
      final overlaps = !calendarDay(other.startDate).isAfter(saved.lastRecordedDay) &&
          !other.lastRecordedDay.isBefore(start);
      final sinceOther = calendarDaysBetween(other.startDate, start);
      final continues = previous == null &&
          sinceOther > 0 &&
          (calendarDaysBetween(other.lastRecordedDay, start) <= 1 ||
              (other.endDate == null && sinceOther <= kOpenPeriodDays));
      if (overlaps || continues) joined.add(other);
    }
    if (previous == null && joined.isNotEmpty) {
      // A new period that runs into one already recorded becomes part of it,
      // under the recorded one's id. Taking the new one away again (undoing
      // an import) must never take the recorded period with it.
      joined.sort((a, b) => a.startDate.compareTo(b.startDate));
      final kept = joined.first;
      saved = _merge(kept, saved);
      for (final other in joined.skip(1)) {
        saved = _merge(saved, other);
      }
    } else {
      for (final other in joined) {
        saved = _merge(saved, other);
      }
    }
    return _apply(
      previous == null && joined.isEmpty
          ? PeriodOutcome.started
          : joined.isEmpty
          ? PeriodOutcome.updated
          : PeriodOutcome.continued,
      remove: [if (previous != null) previous, ...joined],
      add: [saved],
    );
  }

  PeriodEdit remove(String id) {
    final period = _periods.where((p) => p.id == id).firstOrNull;
    if (period == null) return _none(PeriodOutcome.unchanged);
    return _apply(PeriodOutcome.removed, remove: [period]);
  }

  /// Puts back what [change] replaced. Null when those periods were edited
  /// again since, so undo never discards newer work.
  PeriodEdit? undo(PeriodChange change) {
    if (!change.changed) return _none(PeriodOutcome.unchanged);
    final byId = {for (final period in _periods) period.id: period};
    for (final event in change.after) {
      final current = byId[event.id];
      if (current == null || !_same(current, event)) return null;
    }
    final replaced = {for (final event in change.after) event.id};
    if (change.before.any(
      (event) => byId.containsKey(event.id) && !replaced.contains(event.id),
    )) {
      return null;
    }
    return _apply(
      PeriodOutcome.updated,
      remove: change.after,
      add: change.before,
    );
  }

  /// What logging [flow] on [date] means for the recorded periods.
  ///
  /// Light or heavier bleeding joins a period it touches and otherwise starts
  /// one, unless the last start was recent enough that it may be mid-cycle
  /// bleeding. Spotting never does either.
  ({PeriodEdit? edit, PeriodOffer? offer}) linkBleeding(
    DateTime date,
    FlowIntensity? flow, {
    required bool hadBleeding,
  }) {
    final day = calendarDay(date);
    if (flow == null || flow == FlowIntensity.none) {
      final inPeriod = periodOn(day) != null;
      final cleared = flow == FlowIntensity.none || hadBleeding;
      return (
        edit: null,
        offer: inPeriod && cleared
            ? PeriodOffer(PeriodOfferKind.removeDay, day)
            : null,
      );
    }
    if (flow == FlowIntensity.spotting || periodOn(day) != null) {
      return (edit: null, offer: null);
    }
    final edit = start(day, flow: flow);
    final previous = _lastBefore(day);
    final next = _firstAfter(day);
    final near = edit.change.outcome == PeriodOutcome.needsDecision ||
        (edit.change.outcome == PeriodOutcome.started &&
            ((previous != null &&
                    calendarDaysBetween(previous.startDate, day) <
                        kNewPeriodAfterDays) ||
                (next != null &&
                    calendarDaysBetween(day, next.startDate) <
                        kNewPeriodAfterDays)));
    if (near) {
      return (edit: null, offer: PeriodOffer(PeriodOfferKind.start, day));
    }
    return (edit: edit.change.changed ? edit : null, offer: null);
  }

  /// Joins starts that are one bleed recorded more than once: the same day,
  /// overlapping, or a start with no end followed by another within
  /// [kPeriodGapDays] days. Earlier versions created these when "Log period"
  /// was tapped again on day two. Ids in [keepApart] are never merged.
  ({List<CycleEvent> periods, List<PeriodMerge> merges}) mergeRepeats({
    Set<String> keepApart = const {},
  }) {
    final result = <CycleEvent>[];
    final sources = <List<CycleEvent>>[];
    for (final period in _periods) {
      final last = result.lastOrNull;
      if (last != null &&
          !keepApart.contains(period.id) &&
          !sources.last.any((source) => keepApart.contains(source.id))) {
        final gap = calendarDaysBetween(last.lastRecordedDay, period.startDate);
        if (gap <= 0 || (last.endDate == null && gap <= kPeriodGapDays)) {
          result.last = _merge(last, period);
          sources.last.add(period);
          continue;
        }
      }
      result.add(period);
      sources.add([period]);
    }
    return (
      periods: result.reversed.toList(),
      merges: [
        for (var i = 0; i < result.length; i++)
          if (sources[i].length > 1)
            PeriodMerge(kept: result[i], originals: sources[i]),
      ],
    );
  }

  static bool _same(CycleEvent a, CycleEvent b) =>
      a.toJson().toString() == b.toJson().toString();

  /// One period covering both, keeping [a]'s id and flow.
  static CycleEvent _merge(CycleEvent a, CycleEvent b) {
    final start = a.startDate.isBefore(b.startDate) ? a.startDate : b.startDate;
    final later = b.lastRecordedDay.isAfter(a.lastRecordedDay) ? b : a;
    // The cycle runs on from the later start, so its exclusion is the one
    // that described a real cycle.
    final opener = b.startDate.isAfter(a.startDate) ? b : a;
    final last = later.lastRecordedDay;
    final notes = {
      for (final note in [a.notes, b.notes])
        if (note.trim().isNotEmpty) note,
    };
    return a.copyWith(
      startDate: calendarDay(start),
      endDate: later.endDate == null ? null : last,
      confirmedThrough:
          later.endDate == null && last.isAfter(calendarDay(start))
          ? last
          : null,
      symptoms: {...a.symptoms, ...b.symptoms}.toList(),
      notes: notes.join('\n'),
      excludeFromPredictions: opener.excludeFromPredictions,
      predictionExclusionReason: opener.predictionExclusionReason,
      lengthConfirmed: opener.lengthConfirmed,
    );
  }
}
