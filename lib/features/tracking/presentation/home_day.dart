import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/date_helpers.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/life_stage.dart';
import 'calendar_day_sheet.dart' show DayPlace;
import 'home_cycle_dial.dart' show DialCycle;

/// The day Home is about, today until another is chosen.
///
/// The strip, the ring and the date follow [looking] on every day a finger
/// passes. The rest of the page follows [settled], a moment after it stops, so
/// a long flick does not rebuild the page on the way.
class HomeDay {
  HomeDay(DateTime today)
    : looking = ValueNotifier(today),
      settled = ValueNotifier(today);

  final ValueNotifier<DateTime> looking;
  final ValueNotifier<DateTime> settled;
  Timer? _wait;

  void look(DateTime day) {
    looking.value = calendarDay(day);
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 160), () {
      settled.value = looking.value;
    });
  }

  /// At once, for a change that has nothing to do with a finger.
  void jump(DateTime day) {
    _wait?.cancel();
    looking.value = calendarDay(day);
    settled.value = looking.value;
  }

  void dispose() {
    _wait?.cancel();
    looking.dispose();
    settled.dispose();
  }
}

/// The cycle a chosen day belongs to, laid out for the ring.
@immutable
class DayCycle {
  const DayCycle(this.when, this.model, this.day, {this.phases = true});

  final DialCycle when;
  final CyclePhaseModel model;

  /// The chosen day in [model], from 1.
  final int day;
  final bool phases;

  /// Null where the day is in no cycle that can be drawn.
  static DayCycle? of(
    CycleTrackerState data,
    DateTime date,
    CyclePhaseModel? current,
    EstimatePolicy policy, {
    required bool showOvulation,
    required bool phases,
  }) {
    final day = calendarDay(date);
    if (current != null && !day.isBefore(current.cycleStart)) {
      final number = calendarDaysBetween(current.cycleStart, day) + 1;
      if (number <= current.cycleLength || number <= current.dayToday) {
        return DayCycle(DialCycle.current, current, number, phases: phases);
      }
      return _coming(data, day, policy, showOvulation: showOvulation);
    }
    return _past(data, day, policy, showOvulation: showOvulation);
  }

  static DayCycle? _past(
    CycleTrackerState data,
    DateTime day,
    EstimatePolicy policy, {
    required bool showOvulation,
  }) {
    final place = DayPlace.of(data, day, policy);
    if (place == null) return null;
    final start = addCalendarDays(day, 1 - place.cycleDay);
    final next = [
      for (final period in data.periods)
        if (period.startDate.isAfter(start)) calendarDay(period.startDate),
    ].fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    if (next == null) return null;
    final length = calendarDaysBetween(start, next);
    if (length < 10 || length > 90) return null;
    final period = data.periodFor(start);
    final bled = period == null
        ? 1
        : calendarDaysBetween(start, period.lastRecordedDay) + 1;
    return DayCycle(
      DialCycle.past,
      _layout(
        start: start,
        length: length,
        periodDays: bled,
        ovulation: length - (data.prediction?.lutealLength ?? 13) + 1,
        today: data.today,
        showOvulation: showOvulation && place.phase != null,
      ),
      place.cycleDay,
      phases: place.phase != null,
    );
  }

  static DayCycle? _coming(
    CycleTrackerState data,
    DateTime day,
    EstimatePolicy policy, {
    required bool showOvulation,
  }) {
    final ahead = policy.period
        ? data.prediction?.upcomingCycles ?? const <CycleForecast>[]
        : const <CycleForecast>[];
    for (var i = 0; i + 1 < ahead.length; i++) {
      final start = calendarDay(ahead[i].periodStart);
      final next = calendarDay(ahead[i + 1].periodStart);
      if (day.isBefore(start) || !day.isBefore(next)) continue;
      return DayCycle(
        DialCycle.coming,
        _layout(
          start: start,
          length: calendarDaysBetween(start, next),
          periodDays: calendarDaysBetween(start, ahead[i].periodEnd) + 1,
          ovulation: calendarDaysBetween(start, ahead[i].ovulationDate) + 1,
          today: data.today,
          showOvulation: showOvulation,
        ),
        calendarDaysBetween(start, day) + 1,
        phases: policy.phases,
      );
    }
    return null;
  }

  static CyclePhaseModel _layout({
    required DateTime start,
    required int length,
    required int periodDays,
    required int ovulation,
    required DateTime today,
    required bool showOvulation,
  }) {
    final bled = periodDays.clamp(1, length - 3);
    final egg = ovulation.clamp(bled + 2, length - 1);
    CyclePhaseSegment part(CyclePhase phase, int from, int to) =>
        CyclePhaseSegment(
          phase: phase,
          start: addCalendarDays(start, from - 1),
          end: addCalendarDays(start, to - 1),
          startDay: from,
          endDay: to,
          fractionStart: (from - 1) / length,
          fractionWidth: (to - from + 1) / length,
        );
    return CyclePhaseModel(
      cycleStart: start,
      cycleLength: length,
      segments: [
        part(CyclePhase.menstrual, 1, bled),
        part(CyclePhase.follicular, bled + 1, egg - 1),
        part(CyclePhase.ovulation, egg, egg),
        part(CyclePhase.luteal, egg + 1, length),
      ],
      today: today,
      cycleDay: 1,
      nextPeriodStart: addCalendarDays(start, length),
      history: CycleHistoryState.established,
      isIrregular: false,
      cyclesTracked: 0,
      showsFertileWindow: false,
      showsOvulation: showOvulation,
      wasClamped: false,
    );
  }
}

/// What the ring says about a day that is not today. Records are stated;
/// everything else says that it is estimated.
@immutable
class DayWords {
  const DayWords({required this.big, required this.line, this.phase});

  final String big;
  final String line;

  /// Named above [big], always as an estimate.
  final CyclePhase? phase;

  static DayWords of(
    CycleTrackerState data,
    DateTime day,
    DayStatus status, {
    DayCycle? cycle,
    int? cycleDay,
  }) {
    final number = cycle?.day ?? cycleDay;
    final period = data.periodFor(day);
    var phase = cycle != null && cycle.phases
        ? cycle.model.segmentOnDay(cycle.day).phase
        : null;
    if (cycle != null &&
        phase == CyclePhase.ovulation &&
        !cycle.model.showsOvulation) {
      // With ovulation hidden its day belongs to the days before it.
      phase = CyclePhase.follicular;
    }
    final future = day.isAfter(data.today);
    return DayWords(
      big: number == null ? shortDate(day) : 'Day $number',
      // A record, or a likely period day, says more than the phase.
      phase:
          period != null ||
              cycle?.when == DialCycle.current && _past(cycle!) ||
              status == DayStatus.predictedPeriod &&
                  phase != CyclePhase.menstrual
          ? null
          : phase,
      line: switch (status) {
        DayStatus.period when period != null =>
          'Period day ${calendarDaysBetween(period.startDate, day) + 1}',
        DayStatus.period => 'Bleeding logged',
        DayStatus.spotting => 'Spotting logged',
        DayStatus.predictedPeriod => 'Estimated period day',
        DayStatus.fertile => 'Estimated fertile day',
        DayStatus.fertilePossible => 'Could be fertile, estimated',
        DayStatus.ovulation => 'Estimated ovulation',
        DayStatus.pms => 'Estimated PMS day',
        DayStatus.normal when future && phase == null =>
          'Nothing estimated for this day',
        DayStatus.normal => future ? 'Estimated' : '',
      },
    );
  }

  /// Beyond its estimated end a cycle has no phase to name.
  static bool _past(DayCycle cycle) => cycle.day > cycle.model.cycleLength;
}
