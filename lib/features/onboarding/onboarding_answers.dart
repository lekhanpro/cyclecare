import 'package:flutter/foundation.dart' show immutable;
import 'package:intl/intl.dart';

import '../../core/utils/calendar_day.dart';
import '../birth_control/domain/birth_control_method.dart';
import '../tracking/domain/cycle_models.dart';
import '../tracking/domain/cycle_prediction_service.dart';
import '../tracking/domain/life_stage.dart';

/// What happened recently that pauses a cycle.
enum RecentPregnancy { none, birth, ended }

/// Everything first run may learn. Every field has an honest "not answered".
@immutable
class OnboardingAnswers {
  const OnboardingAnswers({
    this.goal,
    this.periodStarts = const {},
    this.cycleLength,
    this.periodLength,
    this.varies = false,
    this.predict = true,
    this.dueDate,
    this.method = BirthControlMethod.none,
    this.recent = RecentPregnancy.none,
    this.recentDate,
    this.pcos = false,
    this.perimenopause = false,
    this.birthYear,
  });

  /// The oldest start asked for. Older history can be added on the calendar.
  static const int monthsBack = 12;

  final TrackingGoal? goal;
  final Set<DateTime> periodStarts;

  /// Null means "not sure", never a hidden 28.
  final int? cycleLength;
  final int? periodLength;
  final bool varies;
  final bool predict;
  final DateTime? dueDate;
  final BirthControlMethod method;
  final RecentPregnancy recent;
  final DateTime? recentDate;
  final bool pcos;
  final bool perimenopause;
  final int? birthYear;

  bool get isPregnant => goal == TrackingGoal.pregnancy;

  /// Perimenopause is a tracking goal of its own, but it never replaces a
  /// goal the person picked for another reason.
  TrackingGoal get effectiveGoal =>
      perimenopause && (goal == null || goal == TrackingGoal.trackPeriods)
      ? TrackingGoal.perimenopause
      : goal ?? TrackingGoal.trackPeriods;

  List<DateTime> get startsNewestFirst =>
      periodStarts.toList()..sort((a, b) => b.compareTo(a));

  /// Adds a start, or removes it when it is already there. A tap close to an
  /// existing start corrects that one: nobody has two periods in ten days.
  OnboardingAnswers toggleStart(DateTime day) {
    final target = calendarDay(day);
    if (periodStarts.contains(target)) {
      return copyWith(periodStarts: {...periodStarts}..remove(target));
    }
    return copyWith(
      periodStarts: {
        for (final start in periodStarts)
          if (calendarDaysBetween(start, target).abs() >= 10) start,
        target,
      },
    );
  }

  bool get hasSituation =>
      pcos || perimenopause || recent != RecentPregnancy.none;

  /// None of the things that change what an estimate can say.
  OnboardingAnswers withoutSituation() => copyWith(
    pcos: false,
    perimenopause: false,
    recent: RecentPregnancy.none,
    recentDate: () => null,
  );

  /// Days between the starts given, newest first.
  List<int> get observedLengths {
    final starts = startsNewestFirst;
    return [
      for (var i = 0; i + 1 < starts.length; i++)
        calendarDaysBetween(starts[i + 1], starts[i]),
    ];
  }

  CyclePreferences preferencesFrom(CyclePreferences base) => base.copyWith(
    averageCycleLength: cycleLength,
    averagePeriodLength: periodLength,
    goal: effectiveGoal,
  );

  /// The same policy the app will use once these answers are saved.
  EstimatePolicy get policy => resolveEstimatePolicy(
    goal: effectiveGoal,
    pregnancyActive: isPregnant,
    // A period after the pregnancy means cycles are back.
    postpartum:
        recent != RecentPregnancy.none &&
        !(recentDate != null &&
            periodStarts.any((d) => d.isAfter(recentDate!))),
    hormonalContraception: method.hormoneTag == 'Hormonal',
    predictPeriods: predict,
  );

  /// The estimate the calendar will open with, or null without a start.
  CyclePrediction? estimate(DateTime today) =>
      const CyclePredictionService().buildPrediction(
        periods: [
          for (final start in startsNewestFirst)
            CycleEvent(id: start.toIso8601String(), startDate: start),
        ],
        preferences: preferencesFrom(const CyclePreferences()),
        referenceDate: today,
      );

  OnboardingAnswers copyWith({
    TrackingGoal? goal,
    Set<DateTime>? periodStarts,
    int? Function()? cycleLength,
    int? Function()? periodLength,
    bool? varies,
    bool? predict,
    DateTime? Function()? dueDate,
    BirthControlMethod? method,
    RecentPregnancy? recent,
    DateTime? Function()? recentDate,
    bool? pcos,
    bool? perimenopause,
    int? Function()? birthYear,
  }) => OnboardingAnswers(
    goal: goal ?? this.goal,
    periodStarts: periodStarts ?? this.periodStarts,
    cycleLength: cycleLength == null ? this.cycleLength : cycleLength(),
    periodLength: periodLength == null ? this.periodLength : periodLength(),
    varies: varies ?? this.varies,
    predict: predict ?? this.predict,
    dueDate: dueDate == null ? this.dueDate : dueDate(),
    method: method ?? this.method,
    recent: recent ?? this.recent,
    recentDate: recentDate == null ? this.recentDate : recentDate(),
    pcos: pcos ?? this.pcos,
    perimenopause: perimenopause ?? this.perimenopause,
    birthYear: birthYear == null ? this.birthYear : birthYear(),
  );
}

/// One sentence that depends on age, or null.
///
/// Under 20: cycles of 21 to 45 days are common in the first years after a
/// first period (ACOG Committee Opinion 651). From 40: cycles often become
/// less regular in the years before menopause (STRAW+10).
String? ageNote(int? birthYear, int thisYear) {
  if (birthYear == null) return null;
  final age = thisYear - birthYear;
  if (age < 20) {
    return 'In the first years of having periods, cycles of 21 to 45 days are '
        'common.';
  }
  if (age >= 40) {
    return 'Cycles often start to vary more in the forties, so ranges may be '
        'wider.';
  }
  return null;
}

/// "Tue 6 Jan", with the year once it is not this one.
String onboardingDay(DateTime day, DateTime today) =>
    DateFormat(day.year == today.year ? 'EEE d MMM' : 'd MMM yyyy').format(day);

/// The first day of the oldest month offered.
DateTime oldestStart(DateTime today) =>
    DateTime(today.year, today.month - OnboardingAnswers.monthsBack, today.day);

/// Day 280 counted from the first day of the last period, the usual
/// convention (ACOG Committee Opinion 700).
DateTime dueDateFromLastPeriod(DateTime lastPeriod) =>
    addCalendarDays(lastPeriod, 280);
