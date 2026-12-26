import '../../../core/utils/date_helpers.dart';
import 'cycle_models.dart';
import 'ovulation_signals.dart';

/// What an estimate was and what it rested on, small enough to store.
class EstimateSnapshot {
  const EstimateSnapshot({
    required this.on,
    required this.lastStart,
    required this.expected,
    required this.earliest,
    required this.latest,
    required this.source,
    required this.history,
    required this.settings,
    this.evidence,
  });

  /// The day it was worked out.
  final DateTime on;
  final DateTime lastStart;
  final DateTime expected;
  final DateTime earliest;
  final DateTime latest;
  final OvulationSource source;
  final DateTime? evidence;

  /// The recorded cycles behind it, as text, to notice when one changes.
  final String history;

  /// The settings behind it, as text.
  final String settings;

  static EstimateSnapshot of(
    CyclePrediction prediction, {
    required DateTime today,
    required DateTime lastStart,
    required List<CycleEvent> periods,
    required CyclePreferences preferences,
  }) => EstimateSnapshot(
    on: calendarDay(today),
    lastStart: calendarDay(lastStart),
    expected: prediction.nextPeriodStart,
    earliest: prediction.periodRangeStart,
    latest: prediction.periodRangeEnd,
    source: prediction.ovulationSource,
    evidence: prediction.ovulationEvidenceDate,
    history: [
      for (final period in periods.take(24))
        '${_day(period.startDate)}'
            '${period.excludeFromPredictions ? 'x' : ''}'
            '${period.lengthConfirmed ? 'c' : ''}',
    ].join(','),
    settings: [
      preferences.averageCycleLength,
      preferences.lutealPhaseLengthChosen ? preferences.lutealPhaseLength : '',
      preferences.profileBirthYear ?? '',
      preferences.goal == TrackingGoal.perimenopause,
    ].join(','),
  );

  Map<String, Object?> toJson() => {
    'on': _day(on),
    'lastStart': _day(lastStart),
    'expected': _day(expected),
    'earliest': _day(earliest),
    'latest': _day(latest),
    'source': source.name,
    'evidence': evidence == null ? null : _day(evidence!),
    'history': history,
    'settings': settings,
  };

  static EstimateSnapshot? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      DateTime day(String key) => DateTime.parse(json[key] as String);
      return EstimateSnapshot(
        on: day('on'),
        lastStart: day('lastStart'),
        expected: day('expected'),
        earliest: day('earliest'),
        latest: day('latest'),
        source: OvulationSource.values.byName(json['source'] as String),
        evidence: json['evidence'] == null ? null : day('evidence'),
        history: json['history'] as String,
        settings: json['settings'] as String,
      );
    } catch (_) {
      return null;
    }
  }

  bool sameDates(EstimateSnapshot other) =>
      expected == other.expected &&
      earliest == other.earliest &&
      latest == other.latest;

  static String _day(DateTime day) =>
      calendarDay(day).toIso8601String().substring(0, 10);
}

enum EstimateChangeReason {
  periodRecorded,
  periodRemoved,
  historyEdited,
  ovulationSignal,
  signalRemoved,
  noPeriodYet,
  settingsChanged,
  recordsChanged,
}

/// Why the estimate moved, in plain sentences.
class EstimateChange {
  const EstimateChange({
    required this.from,
    required this.to,
    required this.reason,
    required this.summary,
    required this.because,
  });

  final EstimateSnapshot from;
  final EstimateSnapshot to;
  final EstimateChangeReason reason;

  /// What changed, for example "Moved 2 days later, from Jun 3 to Jun 5."
  final String summary;

  /// Why, for example "No period has been recorded yet, so earlier days are
  /// ruled out."
  final String because;

  /// Days the middle of the estimate moved. Only meaningful within a cycle.
  int get movedDays => calendarDaysBetween(from.expected, to.expected);

  /// Null when both estimates show the same dates.
  static EstimateChange? between(EstimateSnapshot from, EstimateSnapshot to) {
    if (from.sameDates(to)) return null;
    final (reason, because) = _why(from, to);
    return EstimateChange(
      from: from,
      to: to,
      reason: reason,
      summary: _what(from, to),
      because: because,
    );
  }

  static String _what(EstimateSnapshot from, EstimateSnapshot to) {
    if (to.lastStart != from.lastStart) {
      return 'Your next period is now estimated around '
          '${shortDate(to.expected)}.';
    }
    final moved = calendarDaysBetween(from.expected, to.expected);
    if (moved == 0) {
      int width(EstimateSnapshot s) =>
          calendarDaysBetween(s.earliest, s.latest);
      final change = width(to) - width(from);
      final range = '${shortDate(to.earliest)} to ${shortDate(to.latest)}';
      if (change < 0) return 'The range is narrower: $range.';
      if (change > 0) return 'The range is wider: $range.';
      return 'The range is now $range.';
    }
    final days = moved.abs();
    return 'Moved $days ${days == 1 ? 'day' : 'days'} '
        '${moved > 0 ? 'later' : 'earlier'}, from ${shortDate(from.expected)} '
        'to ${shortDate(to.expected)}.';
  }

  static (EstimateChangeReason, String) _why(
    EstimateSnapshot from,
    EstimateSnapshot to,
  ) {
    if (to.lastStart.isAfter(from.lastStart)) {
      final off = calendarDaysBetween(from.expected, to.lastStart);
      final days = off.abs();
      return (
        EstimateChangeReason.periodRecorded,
        'You recorded a period starting ${shortDate(to.lastStart)}, '
            '${off == 0 ? 'on the day estimated' : '$days ${days == 1 ? 'day' : 'days'} '
                      '${off > 0 ? 'after' : 'before'} the day estimated'}.',
      );
    }
    if (to.lastStart.isBefore(from.lastStart)) {
      return (
        EstimateChangeReason.periodRemoved,
        'Your most recent period was moved or removed.',
      );
    }
    if (to.source != OvulationSource.calendar &&
        (to.source != from.source || to.evidence != from.evidence)) {
      final day = to.evidence == null ? '' : ' on ${shortDate(to.evidence!)}';
      return (
        EstimateChangeReason.ovulationSignal,
        to.source == OvulationSource.lhTest
            ? 'You logged a positive ovulation test$day. Periods usually '
                  'follow ovulation by about two weeks.'
            : 'Your temperatures rose$day. Periods usually follow ovulation '
                  'by about two weeks.',
      );
    }
    if (to.source == OvulationSource.calendar &&
        from.source != OvulationSource.calendar) {
      return (
        EstimateChangeReason.signalRemoved,
        'The ovulation signal from this cycle no longer fits your records.',
      );
    }
    if (to.settings != from.settings) {
      return (
        EstimateChangeReason.settingsChanged,
        'Your cycle settings changed.',
      );
    }
    if (to.history != from.history) {
      return (
        EstimateChangeReason.historyEdited,
        'A past cycle changed, so your usual length was worked out again.',
      );
    }
    if (to.on.isAfter(from.on) && !to.expected.isBefore(from.expected)) {
      return (
        EstimateChangeReason.noPeriodYet,
        'No period has been recorded yet, so earlier days are ruled out.',
      );
    }
    return (EstimateChangeReason.recordsChanged, 'Your records changed.');
  }
}
