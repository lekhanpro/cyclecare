import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/reminders/domain/reminder.dart';
import 'package:cyclecare/features/reminders/domain/reminder_planner.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

Reminder builtIn(ReminderType type) =>
    builtInReminders.firstWhere((r) => r.type == type).copyWith(enabled: true);

EstimatePolicy policy({
  TrackingGoal goal = TrackingGoal.trackPeriods,
  bool pregnant = false,
  bool postpartum = false,
  bool hormonal = false,
  bool predict = true,
  bool fertility = true,
}) => resolveEstimatePolicy(
  goal: goal,
  pregnancyActive: pregnant,
  postpartum: postpartum,
  hormonalContraception: hormonal,
  predictPeriods: predict,
  showFertility: fertility,
);

void main() {
  final now = DateTime(2026, 11, 2, 10);
  final prediction = const CyclePredictionService().buildPrediction(
    periods: [CycleEvent(id: 'p', startDate: DateTime(2026, 10, 20))],
    preferences: const CyclePreferences(),
    referenceDate: now,
  )!;

  ReminderPlan plan(
    Reminder reminder, {
    EstimatePolicy? policy,
    DateTime? at,
    ReminderSettings settings = const ReminderSettings(),
    bool withPrediction = true,
    bool showOvulation = true,
    DateTime? openPeriod,
    bool pillTaken = false,
    bool Function(DateTime)? breakDay,
  }) => planReminder(
    reminder,
    now: at ?? now,
    settings: settings,
    facts: ReminderFacts(
      prediction: withPrediction ? prediction : null,
      policy: policy ?? const EstimatePolicy(stage: LifeStage.cycling),
      showOvulation: showOvulation,
      openPeriodStart: openPeriod,
      pillTakenToday: pillTaken,
      isPillBreakDay: breakDay,
    ),
  );

  final cycleTypes = ReminderType.values.where((t) => t.isCycle);

  group('cycle reminders', () {
    test('cover several cycles, so one missed visit does not end them', () {
      final notices = plan(builtIn(ReminderType.periodReminder)).notices;
      expect(notices, hasLength(3));
      expect(
        [for (final n in notices) calendarDay(n.when)],
        [
          for (final c in prediction.upcomingCycles)
            addCalendarDays(c.periodStart, -2),
        ],
      );
    });

    for (final (name, paused) in [
      ('pregnancy', policy(pregnant: true)),
      ('the pregnancy goal', policy(goal: TrackingGoal.pregnancy)),
      ('after a birth or loss', policy(postpartum: true)),
      ('hormonal contraception', policy(hormonal: true)),
      ('predictions switched off', policy(predict: false)),
    ]) {
      test('say nothing during $name', () {
        for (final type in cycleTypes) {
          final result = plan(
            builtIn(type),
            policy: paused,
            openPeriod: DateTime(2026, 10, 30),
          );
          expect(result.notices, isEmpty, reason: type.name);
          expect(result.waiting, paused.explanation);
        }
      });
    }

    test('hiding fertile days stops only the fertility reminders', () {
      final hidden = policy(fertility: false);
      for (final type in cycleTypes.where((t) => t.needsFertilityEstimate)) {
        expect(plan(builtIn(type), policy: hidden).notices, isEmpty);
      }
      expect(
        plan(builtIn(ReminderType.periodReminder), policy: hidden).notices,
        isNotEmpty,
      );
    });

    test('hiding ovulation stops the ovulation reminder', () {
      expect(
        plan(
          builtIn(ReminderType.ovulationReminder),
          showOvulation: false,
        ).notices,
        isEmpty,
      );
    });

    test('nothing is guessed without a period date', () {
      for (final type in cycleTypes) {
        expect(
          plan(builtIn(type), withPrediction: false).waiting,
          'Waiting for your first period date.',
        );
      }
    });

    test('a late period stops the count of later cycles', () {
      final late = addCalendarDays(prediction.periodRangeEnd, 3);
      final result = plan(builtIn(ReminderType.periodReminder), at: late);
      expect(result.notices, isEmpty);
      expect(result.waiting, contains('later than estimated'));
    });
  });

  group('later than expected', () {
    final reminder = builtIn(ReminderType.latePeriodReminder);

    test('asks once, the day after the whole range has passed', () {
      final notice = plan(reminder).notices.single;
      expect(
        calendarDay(notice.when),
        addCalendarDays(prediction.periodRangeEnd, 1),
      );
      expect(notice.title, 'Has your period started?');
      expect('${notice.title} ${notice.body}'.toLowerCase(), isNot(contains('pregnan')));
    });

    group('as the days pass without a period', () {
      final last = DateTime(2026, 9, 1);
      CyclePrediction forecast(DateTime day) =>
          const CyclePredictionService().buildPrediction(
            periods: [
              for (var i = 0; i < 6; i++)
                CycleEvent(id: 'p$i', startDate: addCalendarDays(last, -28 * i)),
            ],
            preferences: const CyclePreferences(),
            referenceDate: day,
          )!;
      ReminderPlan on(DateTime day, ReminderType type) => planReminder(
        builtIn(type),
        now: DateTime(day.year, day.month, day.day, 0, 5),
        facts: ReminderFacts(
          prediction: forecast(day),
          policy: const EstimatePolicy(stage: LifeStage.cycling),
        ),
      );
      final promptDay = addCalendarDays(
        forecast(addCalendarDays(last, 10)).originalPeriodLatest!,
        1,
      );

      test('the prompt keeps its day instead of moving with the forecast', () {
        for (final day in calendarDayRange(
          addCalendarDays(last, 10),
          promptDay,
        )) {
          final notice = on(day, ReminderType.latePeriodReminder).notices.single;
          expect(calendarDay(notice.when), promptDay, reason: '$day');
          expect(notice.body, contains('29 Sep'));
        }
      });

      test('it arrives as Home turns late, once, and the count stops', () {
        expect(forecast(promptDay).isLate, isTrue);
        expect(forecast(addCalendarDays(promptDay, -1)).isLate, isFalse);
        final after = addCalendarDays(promptDay, 1);
        expect(on(after, ReminderType.latePeriodReminder).notices, isEmpty);
        expect(
          on(after, ReminderType.periodReminder).waiting,
          contains('later than estimated'),
        );
      });

      test('once timing is unknown, reminders ask for the missing date', () {
        final day = addCalendarDays(last, 45);
        expect(forecast(day).isTimingUnknown, isTrue);
        expect(
          on(day, ReminderType.periodReminder).waiting,
          forecast(day).timingUnknownReason,
        );
      });
    });

    test('stays quiet in perimenopause', () {
      expect(
        plan(reminder, policy: policy(goal: TrackingGoal.perimenopause)).notices,
        isEmpty,
      );
    });
  });

  test('the end of a period is asked about once it may be over', () {
    final reminder = builtIn(ReminderType.periodEndReminder);
    expect(plan(reminder).waiting, 'Waiting for your next period.');
    final notice = plan(reminder, openPeriod: DateTime(2026, 10, 30)).notices.single;
    expect(notice.when, DateTime(2026, 11, 4, 19));
  });

  test('LH tests run daily through each window and one day past ovulation', () {
    final notices = plan(builtIn(ReminderType.ovulationTestReminder)).notices;
    final days = [for (final n in notices) calendarDay(n.when)];
    expect(days, contains(addCalendarDays(prediction.ovulationDate, 1)));
    expect(days, isNot(contains(addCalendarDays(prediction.ovulationDate, 2))));
    expect(days.toSet(), hasLength(days.length));
  });

  group('pill', () {
    final pill = builtIn(ReminderType.pillReminder);

    test('repeats daily, and skips today once it is recorded', () {
      expect(plan(pill).notices.single.when, DateTime(2026, 11, 2, 21));
      expect(plan(pill).notices.single.repeat, NoticeRepeat.daily);
      expect(
        plan(pill, pillTaken: true).notices.single.when,
        DateTime(2026, 11, 3, 21),
      );
    });

    test('can skip break days, then falls back to daily so it never stops', () {
      final start = DateTime(2026, 11, 2);
      final notices = plan(
        pill.copyWith(skipBreakDays: true),
        breakDay: (day) => calendarDaysBetween(start, day) % 28 >= 21,
      ).notices;
      final days = [for (final n in notices) calendarDaysBetween(start, n.when)];
      expect(days, contains(20));
      expect(days, isNot(contains(21)));
      expect(days, isNot(contains(27)));
      expect(days, contains(28));
      expect(notices.last.repeat, NoticeRepeat.daily);
      expect(notices.where((n) => n.repeat == NoticeRepeat.daily), hasLength(1));
    });
  });

  group('patch, ring and injection', () {
    test('ask for a date before anything is scheduled', () {
      for (final type in ReminderType.values.where((t) => t.needsStartDate)) {
        expect(plan(builtIn(type)).waiting, isNotNull);
      }
    });

    test('patch: three weekly changes, off in week four, then again', () {
      final notices = plan(
        builtIn(ReminderType.patchReminder).copyWith(startDate: DateTime(2026, 11, 1)),
      ).notices;
      expect([for (final n in notices.take(4)) n.when], [
        DateTime(2026, 11, 8, 9),
        DateTime(2026, 11, 15, 9),
        DateTime(2026, 11, 22, 9),
        DateTime(2026, 11, 29, 9),
      ]);
      expect(notices[2].title, 'Take your patch off today');
      expect(notices[3].title, 'Change your patch today');
    });

    test('ring: out after 21 days even when the app is opened mid-cycle', () {
      final notices = plan(
        builtIn(ReminderType.ringReminder).copyWith(startDate: DateTime(2026, 10, 20)),
      ).notices;
      expect(notices.first.when, DateTime(2026, 11, 10, 9));
      expect(notices.first.title, 'Take your ring out today');
      expect(notices[1].when, DateTime(2026, 11, 17, 9));
    });

    test('injection: a week of notice and the day itself', () {
      final notices = plan(
        builtIn(ReminderType.injectionReminder).copyWith(startDate: DateTime(2026, 9, 1)),
      ).notices;
      expect([for (final n in notices) n.when], [
        DateTime(2026, 11, 24, 9),
        DateTime(2026, 12, 1, 9),
      ]);
    });
  });

  test('water nudges stay between the first and last time', () {
    final notices = plan(builtIn(ReminderType.waterReminder)).notices;
    expect({for (final n in notices) n.when.hour}, {9, 12, 15, 18, 21});
    expect(notices.every((n) => n.when.isAfter(now)), isTrue);
  });

  test('a monthly check never skips February', () {
    final notice = plan(
      builtIn(ReminderType.breastCheckReminder).copyWith(startDate: DateTime(2026, 10, 31)),
    ).notices.single;
    expect(notice.when.day, 28);
    expect(notice.repeat, NoticeRepeat.monthly);
  });

  test('a weekly medicine keeps its weekday', () {
    final notice = plan(
      const Reminder(
        id: 'm',
        type: ReminderType.medicationReminder,
        title: 'Vitamin D',
        body: '',
        hour: 8,
        minute: 0,
      ).copyWith(everyDays: 7, startDate: DateTime(2026, 11, 1)),
    ).notices.single;
    expect(notice.when, DateTime(2026, 11, 8, 8));
    expect(notice.repeat, NoticeRepeat.weekly);
  });

  group('quiet hours', () {
    const quiet = ReminderSettings(quietHours: true);

    test('hold ordinary reminders until they end', () {
      final notice = plan(
        builtIn(ReminderType.dailyLogReminder).copyWith(hour: 23),
        settings: quiet,
      ).notices.single;
      expect(notice.when, DateTime(2026, 11, 3, 7));
    });

    test('never hold back a dose', () {
      final notice = plan(
        builtIn(ReminderType.pillReminder).copyWith(hour: 23),
        settings: quiet,
      ).notices.single;
      expect(notice.when, DateTime(2026, 11, 2, 23));
    });

    test('drop water times inside them', () {
      final notices = plan(
        builtIn(ReminderType.waterReminder),
        settings: quiet.copyWith(quietFrom: 20 * 60),
      ).notices;
      expect({for (final n in notices) n.when.hour}, {9, 12, 15, 18});
    });

    test('work across midnight and within one day', () {
      expect(quiet.isQuiet(23 * 60), isTrue);
      expect(quiet.isQuiet(6 * 60 + 59), isTrue);
      expect(quiet.isQuiet(7 * 60), isFalse);
      final siesta = quiet.copyWith(quietFrom: 13 * 60, quietUntil: 15 * 60);
      expect(siesta.isQuiet(14 * 60), isTrue);
      expect(siesta.isQuiet(23 * 60), isFalse);
    });
  });

  test('clock times stay put when the clocks change', () {
    // Built from calendar parts, so a 23 or 25 hour day cannot move them.
    final reminder = builtIn(ReminderType.periodReminder);
    for (final notice in plan(reminder).notices) {
      expect((notice.when.hour, notice.when.minute), (9, 0));
    }
  });
}
