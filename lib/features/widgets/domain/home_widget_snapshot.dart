import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/utils/date_helpers.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_phase_model.dart';
import '../../tracking/domain/cycle_prediction_service.dart';
import '../../tracking/domain/life_stage.dart';
import '../../tracking/domain/period_editing.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home screen widget snapshot
//
// The Android widgets cannot run Dart, and the app is not running at midnight
// when the widget has to move on to a new day. So the app pre-renders a short
// schedule — one entry per local date for the next [kHomeWidgetDays] days —
// and the widget draws whichever entry matches today's date. A missing or
// stale entry falls back to a neutral "Open CycleCare" on the native side.
//
// Each day is computed the way Home would compute it on that day: a fresh
// prediction from the logged periods with that date as the reference, laid out
// by the same [CyclePhaseModel] Home uses, with the same wording as Home's
// cycle dial ("Period in about 12 days"). That keeps a late period, a
// rolled-forward estimate and the phase on the widget in step with the app.
//
// The ring and the week are the same: worked out here for each date, and only
// drawn on the other side.
//
// Rules carried over from the app:
//  * every forecast is labelled an estimate;
//  * fertility words appear only when the matching Settings switches are on;
//  * discreet mode — chosen for the widget, or implied by the app lock —
//    replaces every entry with neutral text, so no cycle words are ever
//    written to native storage.
// ─────────────────────────────────────────────────────────────────────────────

/// How many local dates the snapshot covers, starting today.
const int kHomeWidgetDays = 60;

/// Snapshot schema version, read by the native renderer.
const int kHomeWidgetSchemaVersion = 2;

/// Colour key for the widget's phase dot. `neutral` carries no phase colour.
abstract final class HomeWidgetPhase {
  static const menstrual = 'menstrual';
  static const follicular = 'follicular';
  static const ovulation = 'ovulation';
  static const luteal = 'luteal';
  static const neutral = 'neutral';
}

/// A cycle as the ring draws it, in 1-based cycle days. Zero means not shown.
@immutable
class HomeWidgetRing {
  const HomeWidgetRing({
    required this.day,
    required this.length,
    required this.period,
    this.fertileFrom = 0,
    this.fertileTo = 0,
    this.ovulation = 0,
  });

  final int day;
  final int length;
  final int period;
  final int fertileFrom;
  final int fertileTo;
  final int ovulation;

  Map<String, int> toJson() => {
        'day': day,
        'length': length,
        'period': period,
        'fertileFrom': fertileFrom,
        'fertileTo': fertileTo,
        'ovulation': ovulation,
      };
}

/// One day in [HomeWidgetEntry.week]. The capital says that something was
/// recorded that day.
abstract final class HomeWidgetMark {
  static const none = '.';
  static const logged = '+';
  static const period = 'p';
  static const spotting = 's';
  static const expected = 'e';
  static const fertile = 'f';
  static const ovulation = 'o';
}

/// A mood or symptom the quick log widget offers.
@immutable
class HomeWidgetQuickItem {
  const HomeWidgetQuickItem({
    required this.id,
    required this.label,
    required this.symbol,
  });

  final String id;
  final String label;
  final String symbol;

  Map<String, String> toJson() => {'id': id, 'label': label, 'symbol': symbol};
}

/// The companion on its widget. Null in a snapshot when it is hidden.
@immutable
class HomeWidgetCompanion {
  const HomeWidgetCompanion({
    required this.asset,
    required this.name,
    required this.line,
  });

  final String asset;
  final String name;

  /// What it says on a date. Empty for nothing.
  final String Function(DateTime date) line;

  Map<String, String> toJson() => {'asset': asset, 'name': name};
}

@immutable
class HomeWidgetEntry {
  const HomeWidgetEntry({
    required this.date,
    required this.title,
    required this.big,
    required this.subtitle,
    required this.detail,
    required this.phase,
    this.ring,
    this.week = '',
    this.line = '',
  });

  /// Local date, `yyyy-MM-dd`.
  final String date;

  /// Small line above the numeral, e.g. "Period in about".
  final String title;

  /// The large value, e.g. "12" or "Today". Empty hides it.
  final String big;

  /// Line under the numeral, e.g. "days · est. Mar 14".
  final String subtitle;

  /// Extra line for the larger widget, e.g. "Cycle day 16 · Luteal".
  final String detail;

  /// One of [HomeWidgetPhase].
  final String phase;

  /// Null when there is no cycle to draw.
  final HomeWidgetRing? ring;

  /// 13 [HomeWidgetMark]s, from six days before [date] to six days after it: a
  /// week that holds the date, whichever day it starts on.
  final String week;

  /// The companion's line.
  final String line;

  Map<String, Object> toJson() => {
        'date': date,
        'title': title,
        'big': big,
        'subtitle': subtitle,
        'detail': detail,
        'phase': phase,
        if (ring != null) 'ring': ring!.toJson(),
        if (week.isNotEmpty) 'week': week,
        if (line.isNotEmpty) 'line': line,
      };

  HomeWidgetEntry _with({required String week, required String line}) =>
      HomeWidgetEntry(
        date: date,
        title: title,
        big: big,
        subtitle: subtitle,
        detail: detail,
        phase: phase,
        ring: ring,
        week: week,
        line: line,
      );

  /// Everything the widget reads aloud, in reading order.
  String get spoken =>
      [title, big, subtitle, detail].where((part) => part.isNotEmpty).join(' ');
}

@immutable
class HomeWidgetSnapshot {
  const HomeWidgetSnapshot({
    required this.discreet,
    required this.actionLabel,
    required this.entries,
    this.weekStart = DateTime.monday,
    this.quick = const [],
    this.companion,
  });

  /// Nothing private may be drawn. The plain faces show the app's own name,
  /// which Android knows best.
  final bool discreet;

  /// A `DateTime` weekday.
  final int weekStart;

  /// Empty when a tap may not record anything.
  final List<HomeWidgetQuickItem> quick;
  final HomeWidgetCompanion? companion;

  /// Label for the larger widget's button.
  final String actionLabel;

  final List<HomeWidgetEntry> entries;

  HomeWidgetEntry? entryFor(DateTime date) {
    final key = homeWidgetDateKey(date);
    for (final entry in entries) {
      if (entry.date == key) return entry;
    }
    return null;
  }

  Map<String, Object> toJson() => {
        'version': kHomeWidgetSchemaVersion,
        'discreet': discreet,
        'actionLabel': actionLabel,
        // java.util.Calendar counts from Sunday, as 1.
        'weekStart': weekStart % 7 + 1,
        'quick': [for (final item in quick) item.toJson()],
        if (companion != null) 'companion': companion!.toJson(),
        'entries': [for (final entry in entries) entry.toJson()],
      };

  /// Deterministic for the same inputs, so callers can skip identical pushes.
  String encode() => jsonEncode(toJson());
}

/// Zero-padded `yyyy-MM-dd` for [date]'s local calendar day. The native side
/// formats today's date the same way with `Locale.US`.
String homeWidgetDateKey(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  final year = date.year.toString().padLeft(4, '0');
  return '$year-${two(date.month)}-${two(date.day)}';
}

/// Whole calendar days from [from] to [to], immune to daylight-saving hours.
int _calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

class HomeWidgetSnapshotBuilder {
  const HomeWidgetSnapshotBuilder({
    this.predictionService = const CyclePredictionService(),
  });

  final CyclePredictionService predictionService;

  static const String brand = 'CycleCare';
  static const String discreetSubtitle = 'Tap to open';
  static const String logActionLabel = 'Log today';

  HomeWidgetSnapshot build({
    required List<CycleEvent> periods,
    required CyclePreferences preferences,
    required DateTime today,
    // Daily logs carry the LH and temperature signals the predictor uses to
    // date ovulation; without them the widget could disagree with the app.
    List<DailyLog> logs = const [],
    bool showFertileWindow = true,
    bool showOvulation = true,
    bool discreet = false,
    // The same answer Home uses. Null keeps the old behaviour for callers
    // that have no policy, such as older tests.
    EstimatePolicy? policy,
    int days = kHomeWidgetDays,
    PredictionContext context = const PredictionContext(),
    int weekStart = DateTime.monday,
    List<HomeWidgetQuickItem> quick = const [],
    HomeWidgetCompanion? companion,
  }) {
    final start = dateOnly(today);
    final dates = [
      for (var i = 0; i < days; i++)
        DateTime(start.year, start.month, start.day + i),
    ];

    HomeWidgetEntry neutral(DateTime date, String subtitle) => HomeWidgetEntry(
      date: homeWidgetDateKey(date),
      title: brand,
      big: '',
      subtitle: subtitle,
      detail: '',
      phase: HomeWidgetPhase.neutral,
    );

    if (discreet) {
      return HomeWidgetSnapshot(
        discreet: true,
        actionLabel: logActionLabel,
        entries: [for (final date in dates) neutral(date, discreetSubtitle)],
      );
    }

    final marks = _Marks(periods, logs);
    HomeWidgetSnapshot snapshot(List<HomeWidgetEntry> entries) =>
        HomeWidgetSnapshot(
          discreet: false,
          actionLabel: logActionLabel,
          entries: entries,
          weekStart: weekStart,
          quick: quick,
          companion: companion,
        );

    // Pregnancy mode replaces the cycle view in the app; a period countdown on
    // the home screen would contradict it.
    // After a birth or a loss the goal is "track periods" again, so the goal
    // alone is not enough: the policy says whether estimates exist at all.
    if (preferences.goal == TrackingGoal.pregnancy ||
        (policy != null && !policy.period)) {
      // Bleeding in pregnancy is not a period, and nobody is reminded of the
      // cycle that led to it: only which days have something recorded.
      final records = preferences.goal != TrackingGoal.pregnancy &&
          policy?.stage != LifeStage.pregnant &&
          policy?.stage != LifeStage.postpartum;
      return snapshot([
        for (final date in dates)
          neutral(date, discreetSubtitle)._with(
            week: marks.week(date, showPeriods: records),
            line: companion?.line(date) ?? '',
          ),
      ]);
    }

    final entries = <HomeWidgetEntry>[];
    for (final date in dates) {
      final prediction = predictionService.buildPrediction(
        periods: periods,
        preferences: preferences,
        referenceDate: date,
        logs: logs,
        context: context,
      );
      final model = CyclePhaseModel.maybeFromPrediction(
        prediction,
        today: date,
        showFertileWindow: showFertileWindow && (policy?.fertility ?? true),
        showOvulation: showOvulation && (policy?.fertility ?? true),
      );
      entries.add(
        (model == null
            ? HomeWidgetEntry(
                date: homeWidgetDateKey(date),
                title: brand,
                big: '',
                subtitle: 'Add your last period',
                detail: 'Tap to start your cycle estimate',
                phase: HomeWidgetPhase.neutral,
              )
            : _cycleEntry(
                date,
                model,
                periods,
                // Hormonal contraception: bleeds, not phases (policy.phases).
                phases: policy?.phases ?? true,
                sayLate: policy?.late ?? true,
                late: prediction?.isLate ?? false,
                unknown: prediction?.isTimingUnknown ?? false,
              ))
            ._with(
          // The same rules as the words beside it: nothing ahead when no date can
          // be estimated, and no fertile days once the period is late.
          week: marks.week(
            date,
            model: (prediction?.isTimingUnknown ?? false) ||
                    (prediction?.isLate ?? false)
                ? null
                : model,
            bleed: (prediction?.isTimingUnknown ?? false) ? null : prediction,
          ),
          line: companion?.line(date) ?? '',
        ),
      );
    }
    return snapshot(entries);
  }

  HomeWidgetEntry _cycleEntry(
    DateTime date,
    CyclePhaseModel model,
    List<CycleEvent> periods, {
    bool phases = true,
    bool sayLate = true,
    bool late = false,
    bool unknown = false,
  }) {
    // As in the app: no date when the cycles vary too much to estimate one,
    // and no phase or fertile days once the period is late.
    if (unknown || (late && !sayLate)) {
      return HomeWidgetEntry(
        date: homeWidgetDateKey(date),
        title: brand,
        big: 'Day ${model.cycleDay}',
        subtitle: unknown ? 'No date estimated' : 'Cycle day ${model.cycleDay}',
        detail: 'Tap to log today',
        phase: HomeWidgetPhase.neutral,
      );
    }
    final next = model.nextPeriodStart;
    final until = _calendarDaysBetween(date, next);
    final nextLabel = shortDate(next);
    final from = model.nextPeriodEarliest;
    final to = model.nextPeriodLatest;
    // An estimate is a range. One that has begun is given from today.
    final range = !model.hasStartRange || from == null || to == null
        ? nextLabel
        : dateRange(from.isBefore(date) ? date : from, to);

    final String title;
    final String big;
    final String subtitle;
    if (until > 0) {
      title = 'Period in about';
      big = '$until';
      subtitle = '${until == 1 ? 'day' : 'days'} · est. $range';
    } else if (until == 0) {
      title = 'Period estimated';
      big = 'Today';
      subtitle = 'Estimate · $range';
    } else {
      title = 'Period estimate was';
      big = '${-until}';
      subtitle = '${-until == 1 ? 'day' : 'days'} ago · est.';
    }

    final named = phases && !late;
    final (phaseLabel, phaseKey) = !named
        ? (null, HomeWidgetPhase.neutral)
        : switch (model.currentPhase) {
            CyclePhase.menstrual => (
              _loggedOn(periods, date) ? 'Period' : 'Period (est.)',
              HomeWidgetPhase.menstrual,
            ),
            CyclePhase.follicular => ('Follicular', HomeWidgetPhase.follicular),
            CyclePhase.ovulation =>
              model.showsOvulation
                  ? ('Ovulation (est.)', HomeWidgetPhase.ovulation)
                  : ('Mid-cycle', HomeWidgetPhase.neutral),
            CyclePhase.luteal => ('Luteal', HomeWidgetPhase.luteal),
          };

    final detail = [
      'Cycle day ${model.cycleDay}',
      ?phaseLabel,
      // Null and false when the fertile window is switched off in Settings.
      if (named && model.isInFertileWindow) 'Fertile window (est.)',
      if (named && model.isInPmsWindow) 'PMS window (est.)',
      if (!model.history.isSufficient) 'Early estimate',
    ].join(' · ');

    return HomeWidgetEntry(
      date: homeWidgetDateKey(date),
      title: title,
      big: big,
      subtitle: subtitle,
      detail: detail,
      phase: phases ? phaseKey : HomeWidgetPhase.neutral,
      ring: HomeWidgetRing(
        day: model.dayToday,
        length: model.cycleLength,
        period: model.segmentOf(CyclePhase.menstrual).endDay,
        fertileFrom: named ? model.fertile?.startDay ?? 0 : 0,
        fertileTo: named ? model.fertile?.endDay ?? 0 : 0,
        ovulation: named && model.showsOvulation
            ? model.segmentOf(CyclePhase.ovulation).startDay
            : 0,
      ),
    );
  }

  /// "Mar 12–16", or "Mar 30–Apr 2" across a month.
  static String dateRange(DateTime from, DateTime to) => !to.isAfter(from)
      ? shortDate(from)
      : from.month == to.month
          ? '${shortDate(from)}–${to.day}'
          : '${shortDate(from)}–${shortDate(to)}';

  /// Whether a logged period (not an estimate) covers [date].
  static bool _loggedOn(List<CycleEvent> periods, DateTime date) =>
      periods.any((period) => period.covers(date));
}

/// The marks of the days around a date. Records are looked up once; what is
/// estimated depends on the date the week is drawn for.
class _Marks {
  _Marks(List<CycleEvent> periods, List<DailyLog> logs)
      : _latest = periods.isEmpty
            ? null
            : periods.reduce(
                (a, b) => a.startDate.isAfter(b.startDate) ? a : b,
              ),
        _period = {
          for (final period in periods)
            for (final day in calendarDayRange(
              period.startDate,
              period.lastRecordedDay,
            ))
              homeWidgetDateKey(day),
        },
        _logs = {for (final log in logs) homeWidgetDateKey(log.date): log};

  final CycleEvent? _latest;
  final Set<String> _period;
  final Map<String, DailyLog> _logs;
  Set<DateTime>? _expectedDays;

  /// Days a period that is still going on probably has left.
  Set<DateTime> _expected(int usualLength) => _expectedDays ??= {
        if (_latest case final latest?)
          ...ActivePeriod.expectedDaysOf(latest, usualLength),
      };

  String week(
    DateTime date, {
    CyclePhaseModel? model,
    CyclePrediction? bleed,
    bool showPeriods = true,
  }) =>
      [
        for (var i = -6; i <= 6; i++)
          _of(addCalendarDays(date, i), date, model, bleed, showPeriods),
      ].join();

  String _of(
    DateTime day,
    DateTime today,
    CyclePhaseModel? model,
    CyclePrediction? bleed,
    bool showPeriods,
  ) {
    final log = _logs[homeWidgetDateKey(day)];
    final logged = log?.hasObservations ?? false;
    final mark = _recorded(day, log, showPeriods) ??
        _estimated(day, today, model, bleed) ??
        HomeWidgetMark.none;
    if (!logged) return mark;
    return mark == HomeWidgetMark.none
        ? HomeWidgetMark.logged
        : mark.toUpperCase();
  }

  String? _recorded(DateTime day, DailyLog? log, bool showPeriods) {
    if (!showPeriods) return null;
    if (_period.contains(homeWidgetDateKey(day))) return HomeWidgetMark.period;
    return switch (log?.flow) {
      null || FlowIntensity.none => null,
      FlowIntensity.spotting => HomeWidgetMark.spotting,
      _ => HomeWidgetMark.period,
    };
  }

  String? _estimated(
    DateTime day,
    DateTime today,
    CyclePhaseModel? model,
    CyclePrediction? bleed,
  ) {
    if (model == null || bleed == null) return null;
    bool within(DateTime from, DateTime to) =>
        !day.isBefore(dateOnly(from)) && !day.isAfter(dateOnly(to));
    // An estimate for a day that has passed is no longer news.
    if (!day.isBefore(today) &&
        (within(bleed.nextPeriodStart, bleed.nextPeriodEnd) ||
            _expected(bleed.averagePeriodLength).contains(day))) {
      return HomeWidgetMark.expected;
    }
    if (model.showsOvulation &&
        model.segmentFor(day)?.phase == CyclePhase.ovulation) {
      return HomeWidgetMark.ovulation;
    }
    return model.isFertileOn(day) ? HomeWidgetMark.fertile : null;
  }
}
