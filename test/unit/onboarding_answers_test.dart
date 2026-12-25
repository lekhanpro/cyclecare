import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/onboarding/onboarding_answers.dart';
import 'package:cyclecare/features/onboarding/onboarding_result.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 20);
  const blank = OnboardingAnswers();

  group('period starts', () {
    test('a tap adds, a second tap removes', () {
      final day = DateTime(2026, 12, 6);
      final one = blank.toggleStart(day);
      expect(one.periodStarts, {day});
      expect(one.toggleStart(day).periodStarts, isEmpty);
    });

    test('a tap a few days off corrects the start instead of adding one', () {
      final moved = blank
          .toggleStart(DateTime(2026, 12, 6))
          .toggleStart(DateTime(2026, 12, 4));
      expect(moved.periodStarts, {DateTime(2026, 12, 4)});
    });

    test('observed lengths come from the dates, newest first', () {
      final answers = blank
          .toggleStart(DateTime(2026, 10, 10))
          .toggleStart(DateTime(2026, 12, 6))
          .toggleStart(DateTime(2026, 11, 8));
      expect(answers.observedLengths, [28, 29]);
    });

    test('the calendar reaches back twelve months', () {
      expect(oldestStart(today), DateTime(2025, 12, 20));
    });
  });

  group('the first estimate', () {
    test('is a range, and earlier starts make it personal', () {
      final one = blank.toggleStart(DateTime(2026, 12, 6));
      final three = blank
          .toggleStart(DateTime(2026, 12, 6))
          .toggleStart(DateTime(2026, 11, 3))
          .toggleStart(DateTime(2026, 10, 1));
      final generic = one.estimate(today)!;
      final personal = three.estimate(today)!;
      expect(generic.nextPeriodStart, addCalendarDays(DateTime(2026, 12, 6), 28));
      expect(personal.averageCycleLength, greaterThan(28));
      expect(personal.nextPeriodStart.isAfter(generic.nextPeriodStart), isTrue);

      final words = describeFirstEstimate(three, today);
      expect(words.title, 'Your first estimate');
      expect(words.headline, contains(' to '));
      expect(words.body, contains('may start'));
      expect(words.body, contains('3 dates'));
    });

    test('is absent, not invented, without a date', () {
      final words = describeFirstEstimate(blank, today);
      expect(words.headline, isNull);
      expect(words.body, contains('next period'));
    });

    test('is absent when the last date is long ago', () {
      final words = describeFirstEstimate(
        blank.toggleStart(DateTime(2026, 6, 1)),
        today,
      );
      expect(words.headline, isNull);
      expect(words.body, contains('a while ago'));
    });

    for (final (name, answers, pause) in [
      (
        'hormonal contraception',
        blank.copyWith(method: BirthControlMethod.implant),
        EstimatePause.hormonal,
      ),
      (
        'a recent birth',
        blank.copyWith(recent: RecentPregnancy.birth),
        EstimatePause.postpartum,
      ),
      (
        'a pregnancy that ended',
        blank.copyWith(recent: RecentPregnancy.ended),
        EstimatePause.postpartum,
      ),
      (
        'estimates declined',
        blank.copyWith(varies: true, predict: false),
        EstimatePause.turnedOff,
      ),
    ]) {
      test('is replaced by the reason with $name', () {
        final withDate = answers.toggleStart(DateTime(2026, 12, 6));
        expect(withDate.policy.pause, pause);
        final words = describeFirstEstimate(withDate, today);
        expect(words.headline, isNull);
        expect(words.body, withDate.policy.explanation);
      });
    }

    test('a period after the pregnancy means cycles are back', () {
      final answers = blank
          .copyWith(
            recent: RecentPregnancy.birth,
            recentDate: () => DateTime(2026, 5, 1),
          )
          .toggleStart(DateTime(2026, 12, 6));
      expect(answers.policy.pause, EstimatePause.none);
    });
  });

  test('a pregnancy shows its week and pauses the rest', () {
    final due = dueDateFromLastPeriod(DateTime(2026, 10, 1));
    expect(due, DateTime(2027, 7, 8));
    final answers = blank.copyWith(
      goal: TrackingGoal.pregnancy,
      dueDate: () => due,
    );
    expect(answers.policy.pause, EstimatePause.pregnancy);
    final words = describeFirstEstimate(answers, today);
    expect(words.headline, 'Week 11, day 3');
  });

  test('perimenopause becomes the goal only when no other was picked', () {
    expect(
      blank.copyWith(perimenopause: true).effectiveGoal,
      TrackingGoal.perimenopause,
    );
    expect(
      blank
          .copyWith(goal: TrackingGoal.tryingToConceive, perimenopause: true)
          .effectiveGoal,
      TrackingGoal.tryingToConceive,
    );
  });

  test('the birth year changes what is said, and only that', () {
    expect(ageNote(null, 2026), isNull);
    expect(ageNote(2010, 2026), contains('21 to 45 days'));
    expect(ageNote(1998, 2026), isNull);
    expect(ageNote(1980, 2026), contains('forties'));
  });
}
