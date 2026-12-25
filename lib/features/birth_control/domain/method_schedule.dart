import '../../../core/utils/calendar_day.dart';
import 'birth_control_method.dart';

/// How long one use of a method lasts.
///
/// The choices are the ones listed on the NHS "how it is used" page (read
/// December 2026) plus the longer licences some clinics use. They are choices,
/// not advice: the person picks what their clinic or leaflet told them.
/// https://www.nhs.uk/contraception/choosing-contraception/how-it-is-used/
class MethodInterval {
  const MethodInterval.days(this.count) : unit = IntervalUnit.days;
  const MethodInterval.weeks(this.count) : unit = IntervalUnit.weeks;
  const MethodInterval.years(this.count) : unit = IntervalUnit.years;
  const MethodInterval._(this.count, this.unit);

  final int count;
  final IntervalUnit unit;

  DateTime after(DateTime start) => switch (unit) {
    IntervalUnit.days => addCalendarDays(start, count),
    IntervalUnit.weeks => addCalendarDays(start, count * 7),
    // 29 February falls back to the 28th rather than spilling into March.
    IntervalUnit.years =>
      start.month == 2 && start.day == 29 && !_leap(start.year + count)
          ? DateTime(start.year + count, 2, 28)
          : DateTime(start.year + count, start.month, start.day),
  };

  static bool _leap(int year) =>
      (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

  String get label =>
      '$count ${count == 1 ? unit.name.substring(0, unit.name.length - 1) : unit.name}';

  /// "every week", "every 13 weeks".
  String get every => count == 1
      ? 'every ${unit.name.substring(0, unit.name.length - 1)}'
      : 'every $label';

  String get code => '${unit.name}:$count';

  static MethodInterval? fromCode(Object? code) {
    if (code is! String) return null;
    final parts = code.split(':');
    if (parts.length != 2) return null;
    final unit = IntervalUnit.values
        .where((u) => u.name == parts[0])
        .firstOrNull;
    final count = int.tryParse(parts[1]);
    if (unit == null || count == null || count < 1 || count > 1000) return null;
    return MethodInterval._(count, unit);
  }

  @override
  bool operator ==(Object other) =>
      other is MethodInterval && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

enum IntervalUnit { days, weeks, years }

enum MethodAction {
  apply('Put on a new patch', 'new patch'),
  change('Change your patch', 'patch change'),
  remove('Take off your patch', 'patch off'),
  insertRing('Put in a new ring', 'new ring'),
  removeRing('Take out your ring', 'ring out'),
  injection('Next injection', 'next injection'),
  replace('Replace or review', 'replacement');

  const MethodAction(this.title, this.short);
  final String title;
  final String short;

  /// The action that begins a new run of the method.
  bool get startsAgain =>
      this == apply ||
      this == insertRing ||
      this == injection ||
      this == replace;
}

class MethodEvent {
  const MethodEvent(this.date, this.action);
  final DateTime date;
  final MethodAction action;
}

/// When a patch, ring, injection, implant or IUD needs doing next.
class MethodSchedule {
  const MethodSchedule({
    required this.method,
    required this.start,
    required this.interval,
    this.withBreak = true,
    this.doneThrough,
    this.remind = false,
    this.history = const [],
  });

  final BirthControlMethod method;

  /// First day of the current patch or ring cycle, or the day of the last
  /// injection or fitting.
  final DateTime start;
  final MethodInterval interval;

  /// Patch and ring only: a hormone-free week after three weeks.
  final bool withBreak;

  /// Everything up to and including this day is marked done.
  final DateTime? doneThrough;
  final bool remind;

  /// Days something was marked done, newest first.
  final List<DateTime> history;

  static bool supports(BirthControlMethod method) =>
      optionsFor(method).isNotEmpty;

  static List<MethodInterval> optionsFor(BirthControlMethod method) =>
      switch (method) {
        BirthControlMethod.patch => const [MethodInterval.weeks(1)],
        BirthControlMethod.ring => const [
          MethodInterval.weeks(3),
          MethodInterval.weeks(4),
        ],
        BirthControlMethod.injection => const [
          MethodInterval.weeks(8),
          MethodInterval.weeks(12),
          MethodInterval.weeks(13),
        ],
        BirthControlMethod.implant => const [
          MethodInterval.years(3),
          MethodInterval.years(5),
        ],
        BirthControlMethod.iud => const [
          MethodInterval.years(3),
          MethodInterval.years(5),
          MethodInterval.years(6),
          MethodInterval.years(8),
        ],
        BirthControlMethod.copperIud => const [
          MethodInterval.years(5),
          MethodInterval.years(10),
        ],
        _ => const [],
      };

  bool get hasBreakChoice =>
      method == BirthControlMethod.patch || method == BirthControlMethod.ring;

  /// Everything due from [start] to the end of this run, oldest first. The
  /// last one starts the next run.
  List<MethodEvent> get events {
    DateTime day(int n) => addCalendarDays(start, n);
    return switch (method) {
      BirthControlMethod.patch =>
        withBreak
            ? [
                MethodEvent(day(7), MethodAction.change),
                MethodEvent(day(14), MethodAction.change),
                MethodEvent(day(21), MethodAction.remove),
                MethodEvent(day(28), MethodAction.apply),
              ]
            : [MethodEvent(day(7), MethodAction.apply)],
      BirthControlMethod.ring =>
        withBreak
            ? [
                MethodEvent(interval.after(start), MethodAction.removeRing),
                MethodEvent(
                  addCalendarDays(interval.after(start), 7),
                  MethodAction.insertRing,
                ),
              ]
            : [MethodEvent(interval.after(start), MethodAction.insertRing)],
      BirthControlMethod.injection => [
        MethodEvent(interval.after(start), MethodAction.injection),
      ],
      _ => [MethodEvent(interval.after(start), MethodAction.replace)],
    };
  }

  /// The first thing not marked done. Past dates stay until they are.
  MethodEvent get next => events.firstWhere(
    (e) => doneThrough == null || e.date.isAfter(doneThrough!),
    orElse: () => events.last,
  );

  /// The schedule after [next] was done on [day].
  MethodSchedule markDone(DateTime day) {
    final event = next;
    return copyWith(
      start: event.action.startsAgain ? calendarDay(day) : start,
      doneThrough: event.action.startsAgain ? null : event.date,
      clearDone: event.action.startsAgain,
      history: [calendarDay(day), ...history].take(100).toList(),
    );
  }

  /// Moves a patch or ring that has been running since [start] to the run in
  /// progress on [today], with everything before today marked done.
  MethodSchedule caughtUpTo(DateTime today) {
    var current = this;
    while (calendarDaysBetween(current.events.last.date, today) > 0) {
      current = current.copyWith(start: current.events.last.date);
    }
    return current.copyWith(doneThrough: addCalendarDays(today, -1));
  }

  /// When to remind: the day itself, and a month ahead for anything that
  /// needs a clinic.
  List<DateTime> remindersFrom(DateTime now) {
    final morning = [
      for (final e in events)
        if (doneThrough == null || e.date.isAfter(doneThrough!)) ...[
          if (interval.unit == IntervalUnit.years)
            addCalendarDays(e.date, -30)
          else if (e.action == MethodAction.injection)
            addCalendarDays(e.date, -7),
          e.date,
        ],
    ];
    return [
      for (final d in morning) DateTime(d.year, d.month, d.day, 9),
    ].where((d) => d.isAfter(now)).toList();
  }

  MethodSchedule copyWith({
    DateTime? start,
    MethodInterval? interval,
    bool? withBreak,
    DateTime? doneThrough,
    bool clearDone = false,
    bool? remind,
    List<DateTime>? history,
  }) => MethodSchedule(
    method: method,
    start: start ?? this.start,
    interval: interval ?? this.interval,
    withBreak: withBreak ?? this.withBreak,
    doneThrough: clearDone ? null : (doneThrough ?? this.doneThrough),
    remind: remind ?? this.remind,
    history: history ?? this.history,
  );

  Map<String, Object?> toJson() => {
    'start': start.toIso8601String(),
    'interval': interval.code,
    'withBreak': withBreak,
    if (doneThrough != null) 'doneThrough': doneThrough!.toIso8601String(),
    'remind': remind,
    'history': [for (final d in history) d.toIso8601String()],
  };

  static MethodSchedule? fromJson(
    BirthControlMethod method,
    Map<String, Object?> json,
  ) {
    DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final start = date(json['start']);
    final interval = MethodInterval.fromCode(json['interval']);
    if (start == null || interval == null || !supports(method)) return null;
    final history = json['history'];
    return MethodSchedule(
      method: method,
      start: calendarDay(start),
      interval: interval,
      withBreak: json['withBreak'] != false,
      doneThrough: date(json['doneThrough']),
      remind: json['remind'] == true,
      history: history is List
          ? history.map(date).whereType<DateTime>().toList()
          : const [],
    );
  }
}
