import 'package:flutter/foundation.dart' show immutable;
import 'package:intl/intl.dart';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import '../../tracking/domain/ovulation_signals.dart';
import 'reminder.dart';

/// Everything recorded or estimated that a reminder may depend on.
@immutable
class ReminderFacts {
  const ReminderFacts({
    this.prediction,
    this.policy = const EstimatePolicy(stage: LifeStage.cycling),
    this.showOvulation = true,
    this.openPeriodStart,
    this.pillTakenToday = false,
    this.isPillBreakDay,
    this.scheduledElsewhere = const {},
  });

  final CyclePrediction? prediction;

  /// The app-wide answer to "may this estimate be used at all".
  final EstimatePolicy policy;
  final bool showOvulation;

  /// Start of the latest period, while no end has been recorded for it.
  final DateTime? openPeriodStart;
  final bool pillTakenToday;

  /// Null until a pack has been set up.
  final bool Function(DateTime day)? isPillBreakDay;

  /// Types whose dates and reminders belong to the birth control schedule.
  /// An older reminder of the same type stays stored but never posts, so one
  /// date cannot notify twice.
  final Set<ReminderType> scheduledElsewhere;
}

enum NoticeRepeat { never, daily, weekly, monthly }

/// One notification the system should be asked to post.
@immutable
class PlannedNotice {
  const PlannedNotice({
    required this.when,
    required this.title,
    required this.body,
    this.repeat = NoticeRepeat.never,
  });

  final DateTime when;
  final String title;
  final String body;
  final NoticeRepeat repeat;
}

/// What a reminder will do next, or why it is waiting.
@immutable
class ReminderPlan {
  const ReminderPlan(this.notices) : waiting = null;
  const ReminderPlan.waiting(String this.waiting) : notices = const [];

  final List<PlannedNotice> notices;
  final String? waiting;
}

/// How long a pill reminder follows the pack before it falls back to daily.
/// The fallback means a pill reminder never goes silent on someone who has
/// not opened the app for two months.
const int _packHorizonDays = 56;

/// Works out every upcoming notice for [reminder]. Pure, so each rule is
/// tested without a phone.
ReminderPlan planReminder(
  Reminder reminder, {
  required ReminderFacts facts,
  required DateTime now,
  ReminderSettings settings = const ReminderSettings(),
}) {
  final type = reminder.type;

  if (facts.scheduledElsewhere.contains(type)) {
    return const ReminderPlan.waiting(
      'Reminded from your schedule on the Contraception screen.',
    );
  }

  if (type.isCycle) {
    // Under hormonal contraception a bleed follows the pack, not a cycle, so
    // `phases` (not `period`) is the gate for every cycle notice.
    if (!facts.policy.phases) {
      return ReminderPlan.waiting(
        facts.policy.explanation ?? 'Estimates are paused.',
      );
    }
    if (type.needsFertilityEstimate && !facts.policy.fertility) {
      return const ReminderPlan.waiting('Fertile days are hidden in Settings.');
    }
    if (type == ReminderType.ovulationReminder && !facts.showOvulation) {
      return const ReminderPlan.waiting(
        'The ovulation day is hidden in Settings.',
      );
    }
    if (type == ReminderType.latePeriodReminder && !facts.policy.late) {
      return const ReminderPlan.waiting(
        'Long gaps are common in perimenopause, so this stays quiet.',
      );
    }
    if (facts.prediction == null) {
      return const ReminderPlan.waiting('Waiting for your first period date.');
    }
    // Later cycles are counted from the next one. Once that is late, or its
    // timing is unknown, there is nothing to count from until a start is
    // recorded. The forecast itself moves on a day at a time, so its current
    // range never looks passed.
    if (type != ReminderType.latePeriodReminder &&
        type != ReminderType.periodEndReminder &&
        (facts.prediction!.isLate ||
            facts.prediction!.isTimingUnknown ||
            facts.prediction!.isBeyondRange(now))) {
      return ReminderPlan.waiting(
        facts.prediction!.timingUnknownReason ??
            'Your period is later than estimated. Waiting for its start date.',
      );
    }
  }

  DateTime at(DateTime day) =>
      DateTime(day.year, day.month, day.day, reminder.hour, reminder.minute);
  // Doses arrive on time. Everything else waits for quiet hours to end.
  DateTime release(DateTime time) =>
      type.isDose ? time : settings.release(time);

  final today = calendarDay(now);

  /// First day from [from] whose notice is still ahead.
  DateTime next(DateTime from) {
    var day = from;
    while (!release(at(day)).isAfter(now)) {
      day = addCalendarDays(day, 1);
    }
    return day;
  }

  PlannedNotice notice(
    DateTime when,
    String title,
    String body, [
    NoticeRepeat repeat = NoticeRepeat.never,
  ]) => reminder.hasOwnWords
      ? PlannedNotice(
          when: when,
          title: reminder.title,
          body: reminder.body,
          repeat: repeat,
        )
      : PlannedNotice(when: when, title: title, body: body, repeat: repeat);

  ReminderPlan dated(Iterable<PlannedNotice> notices, String waiting) {
    final upcoming = [
      for (final n in notices)
        if (n.when.isAfter(now)) n,
    ]..sort((a, b) => a.when.compareTo(b.when));
    return upcoming.isEmpty
        ? ReminderPlan.waiting(waiting)
        : ReminderPlan(upcoming);
  }

  /// Notice for each [anchors] date, worded by how far ahead it lands.
  ReminderPlan ahead(
    Iterable<DateTime> anchors,
    PlannedNotice Function(DateTime when, DateTime anchor, String soon) build,
  ) => dated([
    for (final anchor in anchors)
      () {
        final when = release(
          at(addCalendarDays(anchor, -(reminder.daysBefore ?? 0))),
        );
        return build(when, anchor, _soon(calendarDaysBetween(when, anchor)));
      }(),
  ], 'Waiting for your next cycle.');

  final forecast = facts.prediction;
  final upcoming = forecast?.upcomingCycles ?? const <CycleForecast>[];

  switch (type) {
    case ReminderType.periodReminder:
      final starts = upcoming.isEmpty
          ? {
              forecast!.nextPeriodStart: _range(
                forecast.periodRangeStart,
                forecast.periodRangeEnd,
              ),
            }
          : {
              for (final c in upcoming)
                c.periodStart: _range(
                  c.periodStartEarliest,
                  c.periodStartLatest,
                ),
            };
      return ahead(
        starts.keys,
        (when, anchor, soon) => notice(
          when,
          'Your period may start $soon',
          'Estimated ${starts[anchor]}.',
        ),
      );

    case ReminderType.latePeriodReminder:
      // The range first expected. The current one moves on every day a period
      // does not come, and a prompt tied to it would never arrive.
      final expected = forecast!.originalPeriodStart;
      return dated([
        notice(
          release(
            at(
              addCalendarDays(
                forecast.originalPeriodLatest ?? forecast.periodRangeEnd,
                1,
              ),
            ),
          ),
          'Has your period started?',
          'It was estimated ${expected == null ? _range(forecast.periodRangeStart, forecast.periodRangeEnd) : 'around ${_day(expected)}'}. '
              'Add the date if it has.',
        ),
      ], 'Sent once for this cycle. Waiting for your next period date.');

    case ReminderType.periodEndReminder:
      final started = facts.openPeriodStart;
      if (started == null) {
        return const ReminderPlan.waiting('Waiting for your next period.');
      }
      return dated([
        notice(
          release(at(addCalendarDays(started, forecast!.averagePeriodLength))),
          'Has your period ended?',
          'Add the last day when it has.',
        ),
      ], 'Waiting for your next period.');

    case ReminderType.pmsReminder:
      final starts = {
        if (forecast!.pmsWindowStart case final first?)
          first: forecast.nextPeriodStart,
        for (var i = 0; i + 1 < upcoming.length; i++)
          upcoming[i].pmsWindowStart: upcoming[i + 1].periodStart,
      };
      return ahead(
        starts.keys,
        (when, anchor, soon) => notice(
          when,
          'Premenstrual days may start $soon',
          'Your period is estimated around ${_day(starts[anchor]!)}.',
        ),
      );

    case ReminderType.fertileWindowReminder:
      return ahead(
        {
          forecast!.fertileWindowStart,
          for (final c in upcoming) c.fertileWindowStart,
        },
        (when, anchor, soon) => notice(
          when,
          'Fertile window estimated to start $soon',
          'From about ${_day(anchor)}. Not for use as contraception.',
        ),
      );

    case ReminderType.ovulationReminder:
      return ahead(
        {forecast!.ovulationDate, for (final c in upcoming) c.ovulationDate},
        (when, anchor, soon) => notice(
          when,
          'Ovulation estimated $soon',
          'Around ${_day(anchor)}. Not for use as contraception.',
        ),
      );

    case ReminderType.ovulationTestReminder:
      final windows = [
        // A positive test already dated this cycle, so testing is done.
        if (forecast!.ovulationSource != OvulationSource.lhTest)
          (forecast.fertileWindowStart, forecast.ovulationDate),
        for (final c in upcoming) (c.fertileWindowStart, c.ovulationDate),
      ];
      return dated([
        for (final (from, to) in windows)
          for (final day in calendarDayRange(from, addCalendarDays(to, 1)))
            notice(
              release(at(day)),
              'Time for an LH test',
              'Log the result to refine this cycle’s estimate.',
            ),
      ], 'Waiting for your next cycle.');

    case ReminderType.pillReminder:
      final first = facts.pillTakenToday
          ? next(addCalendarDays(today, 1))
          : next(today);
      final isBreak = facts.isPillBreakDay;
      if (!reminder.skipBreakDays || isBreak == null) {
        return ReminderPlan([
          notice(at(first), 'Pill time', reminder.body, NoticeRepeat.daily),
        ]);
      }
      final end = addCalendarDays(first, _packHorizonDays);
      return ReminderPlan([
        for (final day in calendarDayRange(first, addCalendarDays(end, -1)))
          if (!isBreak(day)) notice(at(day), 'Pill time', reminder.body),
        notice(at(end), 'Pill time', reminder.body, NoticeRepeat.daily),
      ]);

    case ReminderType.patchReminder:
      final start = reminder.startDate;
      if (start == null) {
        return const ReminderPlan.waiting('Add the day your patch went on.');
      }
      // Three weekly patches, then a patch-free week.
      return dated([
        for (final week in _steps(start, 7, today, 12))
          week.index % 4 == 3
              ? notice(
                  at(week.day),
                  'Take your patch off today',
                  'Next patch on ${_day(addCalendarDays(week.day, 7))}.',
                )
              : notice(
                  at(week.day),
                  'Change your patch today',
                  week.index % 4 == 0
                      ? 'This starts a new set of three.'
                      : 'Patch ${week.index % 4 + 1} of 3.',
                ),
      ], 'Waiting for your next patch.');

    case ReminderType.ringReminder:
      final start = reminder.startDate;
      if (start == null) {
        return const ReminderPlan.waiting('Add the day your ring went in.');
      }
      return dated([
        for (final cycle in _steps(start, 28, today, 6)) ...[
          notice(
            at(cycle.day),
            'Put a new ring in today',
            'It comes out on ${_day(addCalendarDays(cycle.day, 21))}.',
          ),
          notice(
            at(addCalendarDays(cycle.day, 21)),
            'Take your ring out today',
            'Next ring in on ${_day(addCalendarDays(cycle.day, 28))}.',
          ),
        ],
      ], 'Waiting for your next ring.');

    case ReminderType.injectionReminder:
      final last = reminder.startDate;
      if (last == null) {
        return const ReminderPlan.waiting(
          'Add the day of your last injection.',
        );
      }
      final due = addCalendarDays(last, reminder.everyDays ?? 91);
      final lead = reminder.daysBefore ?? 0;
      return dated([
        if (lead > 0)
          notice(
            at(addCalendarDays(due, -lead)),
            'Injection due ${_soon(lead)}',
            'Due on ${_day(due)}. A good time to book it.',
          ),
        notice(
          at(due),
          'Your injection is due today',
          'Mark it done to set the next date.',
        ),
      ], 'The due date has passed. Add your latest injection.');

    case ReminderType.waterReminder:
      final step = (reminder.everyHours ?? 3).clamp(1, 12);
      final until = reminder.untilHour ?? 21;
      final times = [
        for (var hour = reminder.hour; hour <= until; hour += step)
          if (!settings.isQuiet(hour * 60 + reminder.minute)) hour,
      ];
      if (times.isEmpty) {
        return const ReminderPlan.waiting(
          'Every water time falls in your quiet hours.',
        );
      }
      return ReminderPlan([
        for (final hour in times)
          () {
            var when = DateTime(
              today.year,
              today.month,
              today.day,
              hour,
              reminder.minute,
            );
            if (!when.isAfter(now)) {
              when = DateTime(
                today.year,
                today.month,
                today.day + 1,
                hour,
                reminder.minute,
              );
            }
            return notice(
              when,
              'Water break',
              reminder.body,
              NoticeRepeat.daily,
            );
          }(),
      ]);

    case ReminderType.breastCheckReminder:
      // Capped at 28 so February is never skipped.
      final target = (reminder.startDate?.day ?? 1).clamp(1, 28);
      var day = DateTime(today.year, today.month, target);
      if (!release(at(day)).isAfter(now)) {
        day = DateTime(today.year, today.month + 1, target);
      }
      return ReminderPlan([
        notice(
          release(at(day)),
          'Monthly breast check',
          reminder.body,
          NoticeRepeat.monthly,
        ),
      ]);

    case ReminderType.dailyLogReminder:
    case ReminderType.temperatureReminder:
    case ReminderType.medicationReminder:
    case ReminderType.customReminder:
      final weekdays = {...?reminder.weekdays};
      if (weekdays.isNotEmpty && weekdays.length < 7) {
        // One weekly notice for each chosen day.
        return dated([
          for (final day in calendarDayRange(today, addCalendarDays(today, 7)))
            if (weekdays.contains(day.weekday) &&
                release(at(day)).isAfter(now) &&
                weekdays.remove(day.weekday))
              notice(
                release(at(day)),
                reminder.title,
                reminder.body,
                NoticeRepeat.weekly,
              ),
        ], 'Setting up');
      }
      final weekly = reminder.everyDays == 7;
      var day = next(today);
      if (weekly) {
        final weekday = (reminder.startDate ?? today).weekday;
        while (day.weekday != weekday) {
          day = addCalendarDays(day, 1);
        }
      }
      return ReminderPlan([
        notice(
          release(at(day)),
          reminder.title,
          reminder.body,
          weekly ? NoticeRepeat.weekly : NoticeRepeat.daily,
        ),
      ]);
  }
}

/// Dates every [step] days after [start], the first at or before [today] so
/// a later part of a running cycle is not lost.
Iterable<({int index, DateTime day})> _steps(
  DateTime start,
  int step,
  DateTime today,
  int count,
) sync* {
  final elapsed = calendarDaysBetween(start, today);
  final from = elapsed <= 0 ? 0 : elapsed ~/ step;
  for (var i = from; i <= from + count; i++) {
    yield (index: i, day: addCalendarDays(calendarDay(start), i * step));
  }
}

String _day(DateTime day) => DateFormat('EEE d MMM').format(day);

String _range(DateTime from, DateTime to) => calendarDaysBetween(from, to) == 0
    ? 'around ${_day(from)}'
    : 'between ${_day(from)} and ${_day(to)}';

String _soon(int days) => switch (days) {
  <= 0 => 'today',
  1 => 'tomorrow',
  _ => 'in about $days days',
};
