import '../../../core/utils/calendar_day.dart';
import '../pregnancy_content.dart';

/// What a due date was worked out from.
///
/// Offsets are days from the entered date to the due date. 280 days from the
/// last period is the ACOG Committee Opinion 700 convention; conception and
/// transfer dates use the same 266 days from fertilisation.
enum PregnancyDating {
  lastPeriod('Last period', 'First day of your last period', 280),
  dueDate('Due date or scan', 'Due date from your scan or clinic', 0),
  conception('Conception', 'Date of conception', 266),
  ivfDay5('IVF, day 5', 'Date of the day 5 embryo transfer', 261),
  ivfDay3('IVF, day 3', 'Date of the day 3 embryo transfer', 263);

  const PregnancyDating(this.label, this.question, this.daysToDue);

  final String label;
  final String question;
  final int daysToDue;

  DateTime dueFrom(DateTime date) => addCalendarDays(date, daysToDue);

  /// Dates that can describe a pregnancy in progress on [today]: from the
  /// first day of the last period up to two weeks past the due date.
  ({DateTime first, DateTime last}) rangeOn(DateTime today) => (
    first: addCalendarDays(today, -PregnancyState.overdueDays - daysToDue),
    last: this == dueDate
        ? addCalendarDays(today, PregnancyState.gestationDays)
        : calendarDay(today),
  );

  static PregnancyDating? fromName(String? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

class PregnancyState {
  const PregnancyState({
    this.isActive = false,
    this.dueDate,
    this.dating,
    this.datingDate,
    DateTime? today,
  }) : _today = today;

  final bool isActive;
  final DateTime? dueDate;

  /// Null for dates saved before the method was recorded.
  final PregnancyDating? dating;
  final DateTime? datingDate;
  final DateTime? _today;

  /// A full term measured from the last menstrual period: 40 weeks.
  static const int gestationDays = 280;

  /// Two weeks past the due date can still be entered and shown.
  static const int overdueDays = 14;

  DateTime get today => calendarDay(_today ?? DateTime.now());

  /// First day of the last period, or its equivalent for other dating.
  DateTime? get gestationStart =>
      dueDate == null ? null : addCalendarDays(dueDate!, -gestationDays);

  /// Days since [gestationStart], 0 to 294.
  int get daysPregnant => gestationStart == null
      ? 0
      : calendarDaysBetween(
          gestationStart!,
          today,
        ).clamp(0, gestationDays + overdueDays);

  /// Completed weeks, 0 to 42.
  int get weeksPregnant => daysPregnant ~/ 7;

  /// Days past the completed week, 0 to 6.
  int get dayOfWeek => daysPregnant % 7;

  /// "10 weeks + 2 days", the way gestation is written in maternity notes.
  String get gestationLabel {
    final weeks = weeksPregnant;
    final days = dayOfWeek;
    return '$weeks ${weeks == 1 ? 'week' : 'weeks'} + '
        '$days ${days == 1 ? 'day' : 'days'}';
  }

  /// Calendar days to the due date; negative once it has passed.
  int get daysToDue =>
      dueDate == null ? 0 : calendarDaysBetween(today, dueDate!);

  int get daysUntilDue => daysToDue < 0 ? 0 : daysToDue;
  bool get isOverdue => dueDate != null && daysToDue < 0;
  int get daysOverdue => daysToDue < 0 ? -daysToDue : 0;

  /// More than two weeks past the due date: the record needs updating.
  bool get isBeyondRange => daysOverdue > overdueDays;

  /// "Due today", "12 days to go", "3 days past your due date".
  String get dueLabel => switch (daysToDue) {
    0 => 'Due today',
    1 => '1 day to go',
    -1 => '1 day past your due date',
    < 0 => '$daysOverdue days past your due date',
    _ => '$daysToDue days to go',
  };

  double get progress => (daysPregnant / gestationDays).clamp(0.0, 1.0);
  int get trimester => PregnancyContent.trimesterFor(weeksPregnant);

  /// Movement is usually first felt between 16 and 24 weeks (NHS).
  bool get showsMovement => isActive && weeksPregnant >= 16;

  PregnancyState withToday(DateTime day) => PregnancyState(
    isActive: isActive,
    dueDate: dueDate,
    dating: dating,
    datingDate: datingDate,
    today: day,
  );
}
