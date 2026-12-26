import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/units.dart';
import 'cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Hydration
//
// Pure helpers around `DailyLog.waterMl`. Two rules shape everything here:
//
//  • "Not logged" (null) and "logged nothing" (0) are different observations
//    and must stay different, including after an undo.
//  • A goal is optional. Without one there is no percentage, no ring fill and
//    no "goal reached" — only the amount the person recorded.
//
// Nothing here is advice about how much anyone should drink.
// ─────────────────────────────────────────────────────────────────────────────

/// Largest daily total these helpers will write, in millilitres.
///
/// Matches the `waterMl` range accepted by `DailyLogValidator` (and the
/// catalogue field), so a log produced by [addWater] always saves.
const int maxDailyWaterMl = 10000;

/// Common quick-add amounts for a "glass" control, in millilitres.
const List<int> hydrationQuickAddMl = [150, 250, 500];

/// One day's recorded water against an optional goal.
class HydrationProgress {
  const HydrationProgress({
    required this.loggedMl,
    this.goalMl,
    this.unit = VolumeUnit.millilitres,
  });

  /// How amounts are written. Stored values stay in millilitres.
  final VolumeUnit unit;

  /// Recorded total. Null means water was not logged that day, which is not
  /// the same as an explicit 0.
  final int? loggedMl;

  /// The person's own goal, or null when they have not set one.
  final int? goalMl;

  bool get isLogged => loggedMl != null;

  /// True only for a positive goal; a missing, zero or negative goal makes no
  /// progress claims.
  bool get hasGoal => (goalMl ?? 0) > 0;

  /// The recorded total for display, 0 when nothing is logged. Check
  /// [isLogged] before describing a 0 as an observation.
  int get totalMl => loggedMl ?? 0;

  /// 0..1 share of the goal for a ring or bar, or null when there is no goal.
  /// Capped at 1; use [percent] for the uncapped figure.
  double? get fraction {
    if (!hasGoal) return null;
    return (totalMl / goalMl!).clamp(0.0, 1.0).toDouble();
  }

  /// Whole-number percentage of the goal (may exceed 100), or null when there
  /// is no goal.
  int? get percent {
    if (!hasGoal) return null;
    return (totalMl * 100 / goalMl!).round();
  }

  /// Millilitres left to reach the goal (never negative), or null when there
  /// is no goal.
  int? get remainingMl {
    if (!hasGoal) return null;
    final left = goalMl! - totalMl;
    return left < 0 ? 0 : left;
  }

  /// False when there is no goal: nothing can be "reached".
  bool get goalReached => hasGoal && totalMl >= goalMl!;

  String _show(int ml) =>
      unit == VolumeUnit.millilitres ? formatWaterMl(ml) : unit.show(ml);

  /// Short status line, e.g. "750 ml of 2,000 ml" or "750 ml logged".
  String get summary {
    final amount = _show(totalMl);
    if (!hasGoal) {
      return isLogged ? '$amount logged' : 'No water logged yet';
    }
    return '$amount of ${_show(goalMl!)}';
  }

  /// Spoken description for assistive technology. States the goal as the
  /// person's own, and never implies a recommendation.
  String get semanticsLabel {
    final words = unit.label.toLowerCase();
    int amount(int ml) => unit.fromMillilitres(ml).round();
    if (!hasGoal) {
      return isLogged
          ? 'Water logged today: ${amount(totalMl)} $words. No goal set.'
          : 'No water logged today. No goal set.';
    }
    final base =
        'Water logged today: ${amount(totalMl)} of '
        '${amount(goalMl!)} $words, $percent percent of your goal.';
    return goalReached ? '$base Goal reached.' : base;
  }
}

/// Progress for [log] against [goalMl]. A null [log] is a day with nothing
/// logged.
HydrationProgress hydrationProgress(
  DailyLog? log, {
  int? goalMl,
  VolumeUnit unit = VolumeUnit.millilitres,
}) => HydrationProgress(loggedMl: log?.waterMl, goalMl: goalMl, unit: unit);

/// "1,250 ml" — plain millilitres with a thousands separator.
String formatWaterMl(int ml) {
  final digits = ml.abs().toString();
  final buffer = StringBuffer(ml < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '$buffer ml';
}

/// The result of one water change, with what is needed to undo it exactly.
class WaterEdit {
  const WaterEdit({
    required this.log,
    required this.previousMl,
    required this.createdLog,
    required this.appliedMl,
  });

  /// Builds the edit for adding [ml] (negative removes) on [date].
  ///
  /// [existing] is the log already stored for that day, or null when there is
  /// none. Every other field of [existing] is kept as it is.
  factory WaterEdit.add(DailyLog? existing, DateTime date, int ml) {
    if (existing != null && !isSameDate(existing.date, date)) {
      throw ArgumentError.value(
        date,
        'date',
        'must be the same day as the existing log',
      );
    }
    final previous = existing?.waterMl;
    final before = previous ?? 0;
    if (ml <= 0 && previous == null) {
      // Removing from (or adding 0 to) a day with no water logged must not
      // turn "not logged" into an explicit 0.
      final base = existing ?? DailyLog(date: dateOnly(date));
      return WaterEdit(
        log: base,
        previousMl: null,
        createdLog: existing == null,
        appliedMl: 0,
      );
    }
    final int next;
    if (ml >= 0) {
      // A stored total above the cap (an older or imported record) is never
      // lowered by adding to it.
      next = before >= maxDailyWaterMl
          ? before
          : (before + ml > maxDailyWaterMl ? maxDailyWaterMl : before + ml);
    } else {
      next = before + ml < 0 ? 0 : before + ml;
    }
    final base = existing ?? DailyLog(date: dateOnly(date));
    return WaterEdit(
      log: base.copyWith(waterMl: next),
      previousMl: previous,
      createdLog: existing == null,
      appliedMl: next - before,
    );
  }

  /// The log to save.
  final DailyLog log;

  /// `waterMl` before the change; null when it was not logged.
  final int? previousMl;

  /// True when no log existed for the day before this change.
  final bool createdLog;

  /// What the total actually moved by after limits were applied. Differs from
  /// the requested amount when the total hit 0 or [maxDailyWaterMl].
  final int appliedMl;

  /// True when the request changed nothing (already at a limit, or 0 ml).
  /// When true there is nothing to save: the caller should not write [log]
  /// (for a day with no log it would be an empty record).
  bool get isNoOp => appliedMl == 0 && log.waterMl == previousMl;

  /// The log with this change taken back.
  ///
  /// Pass the latest stored log as [current] so fields edited since the
  /// change are kept; only `waterMl` is restored to [previousMl], including
  /// back to "not logged".
  DailyLog undo([DailyLog? current]) =>
      undoWater(current ?? log, previousMl: previousMl);

  /// True when undoing would leave a log with no observations at all, so the
  /// caller should delete the day's log rather than save an empty one.
  bool undoLeavesEmptyLog([DailyLog? current]) =>
      !undo(current).hasObservations;
}

/// Returns the log to save after adding [ml] of water on [date].
///
/// * [existing] null creates a log for [date] holding only the water total.
/// * Every other field of [existing] is preserved untouched.
/// * The total is kept within 0..[maxDailyWaterMl]; a negative [ml] removes
///   water and stops at 0 (an explicit zero, not "not logged").
///
/// Use [WaterEdit.add] when the change needs an undo.
DailyLog addWater(DailyLog? existing, DateTime date, int ml) =>
    WaterEdit.add(existing, date, ml).log;

/// Restores [current]'s water to [previousMl], the value captured before an
/// [addWater]. A null [previousMl] puts the field back to "not logged" rather
/// than 0. Every other field is preserved.
DailyLog undoWater(DailyLog current, {required int? previousMl}) =>
    current.copyWith(waterMl: previousMl);
