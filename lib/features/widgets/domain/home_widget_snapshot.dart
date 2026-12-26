import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/utils/date_helpers.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_phase_model.dart';
import '../../tracking/domain/cycle_prediction_service.dart';
import '../../tracking/domain/life_stage.dart';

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
const int kHomeWidgetSchemaVersion = 1;

/// Colour key for the widget's phase dot. `neutral` carries no phase colour.
abstract final class HomeWidgetPhase {
  static const menstrual = 'menstrual';
  static const follicular = 'follicular';
  static const ovulation = 'ovulation';
  static const luteal = 'luteal';
  static const neutral = 'neutral';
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

  Map<String, Object> toJson() => {
    'date': date,
    'title': title,
    'big': big,
    'subtitle': subtitle,
    'detail': detail,
    'phase': phase,
  };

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
  });

  final bool discreet;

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

    // Pregnancy mode replaces the cycle view in the app; a period countdown on
    // the home screen would contradict it.
    // After a birth or a loss the goal is "track periods" again, so the goal
    // alone is not enough: the policy says whether estimates exist at all.
    if (preferences.goal == TrackingGoal.pregnancy ||
        (policy != null && !policy.period)) {
      return HomeWidgetSnapshot(
        discreet: false,
        actionLabel: logActionLabel,
        entries: [for (final date in dates) neutral(date, discreetSubtitle)],
      );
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
        model == null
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
              ),
      );
    }
    return HomeWidgetSnapshot(
      discreet: false,
      actionLabel: logActionLabel,
      entries: entries,
    );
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

    final String title;
    final String big;
    final String subtitle;
    if (until > 0) {
      title = 'Period in about';
      big = '$until';
      subtitle = '${until == 1 ? 'day' : 'days'} · est. $nextLabel';
    } else if (until == 0) {
      title = 'Period estimated';
      big = 'Today';
      subtitle = 'Estimate · $nextLabel';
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
      phase: phaseKey,
    );
  }

  /// Whether a logged period (not an estimate) covers [date].
  static bool _loggedOn(List<CycleEvent> periods, DateTime date) {
    final day = dateOnly(date);
    for (final period in periods) {
      final start = dateOnly(period.startDate);
      final end = dateOnly(period.endDate ?? period.startDate);
      if (!day.isBefore(start) && !day.isAfter(end)) return true;
    }
    return false;
  }
}
