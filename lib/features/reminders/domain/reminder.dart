import 'package:flutter/foundation.dart' show immutable;

/// Every kind of notice CycleCare can send.
///
/// Names are persisted, so existing ones never change. New kinds are appended.
enum ReminderType {
  periodReminder,
  ovulationReminder,
  fertileWindowReminder,
  dailyLogReminder,
  pillReminder,
  customReminder,
  latePeriodReminder,
  periodEndReminder,
  pmsReminder,
  patchReminder,
  ringReminder,
  injectionReminder,
  medicationReminder,
  waterReminder,
  temperatureReminder,
  ovulationTestReminder,
  breastCheckReminder;

  /// The name shown inside the app. Never put in a discreet notification.
  String get label => switch (this) {
    periodReminder => 'Period coming up',
    latePeriodReminder => 'Period later than expected',
    periodEndReminder => 'Period may have ended',
    pmsReminder => 'Premenstrual days',
    fertileWindowReminder => 'Fertile window',
    ovulationReminder => 'Ovulation day',
    ovulationTestReminder => 'Ovulation (LH) tests',
    temperatureReminder => 'Morning temperature',
    pillReminder => 'Pill',
    patchReminder => 'Patch change',
    ringReminder => 'Ring in and out',
    injectionReminder => 'Injection due',
    medicationReminder => 'Medicine',
    waterReminder => 'Water',
    dailyLogReminder => 'Daily check-in',
    breastCheckReminder => 'Breast check',
    customReminder => 'Your own reminder',
  };

  /// Reads period estimates, so it stops wherever those are paused.
  bool get needsPeriodEstimate => switch (this) {
    periodReminder ||
    latePeriodReminder ||
    periodEndReminder ||
    pmsReminder => true,
    _ => false,
  };

  /// Reads ovulation estimates, so it stops wherever those are hidden.
  bool get needsFertilityEstimate => switch (this) {
    fertileWindowReminder || ovulationReminder || ovulationTestReminder => true,
    _ => false,
  };

  bool get isCycle => needsPeriodEstimate || needsFertilityEstimate;

  /// A dose or a change of method: it can be ticked off from the notification
  /// and quiet hours never hold it back.
  bool get isDose => switch (this) {
    pillReminder ||
    patchReminder ||
    ringReminder ||
    injectionReminder ||
    medicationReminder => true,
    _ => false,
  };

  bool get hasNotice => switch (this) {
    periodReminder ||
    pmsReminder ||
    fertileWindowReminder ||
    ovulationReminder ||
    injectionReminder => true,
    _ => false,
  };

  /// Needs the day a patch went on, a ring went in, or an injection was given.
  bool get needsStartDate => switch (this) {
    patchReminder || ringReminder || injectionReminder => true,
    _ => false,
  };

  /// People can add more than one of these, with their own name.
  bool get isUserNamed => this == customReminder || this == medicationReminder;
}

@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    this.daysBefore,
    this.enabled = true,
    this.createdAt,
    this.textEdited = false,
    this.startDate,
    this.everyDays,
    this.everyHours,
    this.untilHour,
    this.skipBreakDays = false,
    this.weekdays,
  });

  final String id;
  final ReminderType type;
  final String title;
  final String body;
  final int hour;
  final int minute;

  /// Days of notice before an estimated or calculated date.
  final int? daysBefore;
  final bool enabled;
  final DateTime? createdAt;

  /// True once the person wrote their own words for a built-in reminder.
  final bool textEdited;

  /// Patch on, ring in, last injection, or the day a monthly check falls on.
  final DateTime? startDate;

  /// Injection interval, or 7 for a weekly medicine or custom reminder.
  final int? everyDays;

  /// Water: hours between nudges, from [hour] until [untilHour].
  final int? everyHours;
  final int? untilHour;

  /// Pill: stay quiet on the break days of the recorded pack.
  final bool skipBreakDays;

  /// Medicine: only on these weekdays, Monday 1 to Sunday 7. Null is every
  /// day, or what [everyDays] says.
  final List<int>? weekdays;

  /// What the reminder is called in the app.
  String get name => type.isUserNamed ? title : type.label;

  /// Words the person wrote themselves are used exactly as written, including
  /// in discreet mode: they already chose what a lock screen may say.
  bool get hasOwnWords => type == ReminderType.customReminder || textEdited;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'title': title,
    'body': body,
    'hour': hour,
    'minute': minute,
    'daysBefore': daysBefore,
    'enabled': enabled,
    'createdAt': createdAt?.toIso8601String(),
    if (textEdited) 'textEdited': true,
    if (startDate != null) 'startDate': startDate!.toIso8601String(),
    if (everyDays != null) 'everyDays': everyDays,
    if (everyHours != null) 'everyHours': everyHours,
    if (untilHour != null) 'untilHour': untilHour,
    if (skipBreakDays) 'skipBreakDays': true,
    if (weekdays != null) 'weekdays': weekdays,
  };

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
    id: json['id'] as String,
    type: ReminderType.values.firstWhere(
      (e) => e.name == json['type'],
      orElse: () => ReminderType.customReminder,
    ),
    title: json['title'] as String,
    body: json['body'] as String,
    hour: json['hour'] as int,
    minute: json['minute'] as int,
    daysBefore: json['daysBefore'] as int?,
    enabled: json['enabled'] as bool? ?? true,
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    textEdited: json['textEdited'] as bool? ?? false,
    startDate: DateTime.tryParse(json['startDate'] as String? ?? ''),
    everyDays: json['everyDays'] as int?,
    everyHours: json['everyHours'] as int?,
    untilHour: json['untilHour'] as int?,
    skipBreakDays: json['skipBreakDays'] as bool? ?? false,
    weekdays: switch (json['weekdays']) {
      final List<dynamic> days => [
        for (final d in days)
          if (d is int && d >= 1 && d <= 7) d,
      ],
      _ => null,
    },
  );

  Reminder copyWith({
    String? id,
    ReminderType? type,
    String? title,
    String? body,
    int? hour,
    int? minute,
    int? daysBefore,
    bool? enabled,
    DateTime? createdAt,
    bool? textEdited,
    DateTime? startDate,
    int? everyDays,
    int? everyHours,
    int? untilHour,
    bool? skipBreakDays,
    Object? weekdays = _keep,
  }) => Reminder(
    id: id ?? this.id,
    type: type ?? this.type,
    title: title ?? this.title,
    body: body ?? this.body,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    daysBefore: daysBefore ?? this.daysBefore,
    enabled: enabled ?? this.enabled,
    createdAt: createdAt ?? this.createdAt,
    textEdited: textEdited ?? this.textEdited,
    startDate: startDate ?? this.startDate,
    everyDays: everyDays ?? this.everyDays,
    everyHours: everyHours ?? this.everyHours,
    untilHour: untilHour ?? this.untilHour,
    skipBreakDays: skipBreakDays ?? this.skipBreakDays,
    weekdays: weekdays == _keep ? this.weekdays : weekdays as List<int>?,
  );

  static const Object _keep = Object();

  /// Null when every value is usable. A stored reminder is never replaced by
  /// one that cannot be scheduled.
  String? get problem {
    if (id.isEmpty || title.trim().isEmpty) return 'Give the reminder a name.';
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return 'Choose a valid time.';
    }
    if ((daysBefore ?? 0) < 0 || (daysBefore ?? 0) > 30) {
      return 'Choose up to 30 days of notice.';
    }
    if (everyDays != null && (everyDays! < 1 || everyDays! > 366)) {
      return 'Choose an interval of 1 to 366 days.';
    }
    if (everyHours != null && (everyHours! < 1 || everyHours! > 12)) {
      return 'Choose every 1 to 12 hours.';
    }
    if (untilHour != null && (untilHour! < 0 || untilHour! > 23)) {
      return 'Choose a valid end time.';
    }
    return null;
  }
}

/// One of each built-in reminder, off unless it says otherwise.
///
/// The first five ids shipped in earlier versions and must stay.
const List<Reminder> builtInReminders = [
  Reminder(
    id: 'period_reminder_default',
    type: ReminderType.periodReminder,
    title: 'Period coming up',
    body: 'Your period may start soon.',
    hour: 9,
    minute: 0,
    daysBefore: 2,
  ),
  Reminder(
    id: 'late_period_default',
    type: ReminderType.latePeriodReminder,
    title: 'Period later than expected',
    body: 'Has your period started?',
    hour: 9,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'period_end_default',
    type: ReminderType.periodEndReminder,
    title: 'Period may have ended',
    body: 'Has your period ended?',
    hour: 19,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'pms_default',
    type: ReminderType.pmsReminder,
    title: 'Premenstrual days',
    body: 'The days before your period may start soon.',
    hour: 9,
    minute: 0,
    daysBefore: 0,
    enabled: false,
  ),
  Reminder(
    id: 'fertile_window_reminder_default',
    type: ReminderType.fertileWindowReminder,
    title: 'Fertile window',
    body: 'Your estimated fertile window starts soon.',
    hour: 9,
    minute: 0,
    daysBefore: 1,
    enabled: false,
  ),
  Reminder(
    id: 'ovulation_reminder_default',
    type: ReminderType.ovulationReminder,
    title: 'Ovulation day',
    body: 'Your estimated ovulation day is near.',
    hour: 9,
    minute: 0,
    daysBefore: 1,
    enabled: false,
  ),
  Reminder(
    id: 'ovulation_test_default',
    type: ReminderType.ovulationTestReminder,
    title: 'Ovulation (LH) tests',
    body: 'Time for an LH test.',
    hour: 14,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'temperature_default',
    type: ReminderType.temperatureReminder,
    title: 'Morning temperature',
    body: 'Take your temperature before you get up.',
    hour: 7,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'pill_reminder_default',
    type: ReminderType.pillReminder,
    title: 'Pill',
    body: 'Time to take your pill.',
    hour: 21,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'patch_default',
    type: ReminderType.patchReminder,
    title: 'Patch change',
    body: 'Patch change day.',
    hour: 9,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'ring_default',
    type: ReminderType.ringReminder,
    title: 'Ring in and out',
    body: 'Ring day.',
    hour: 9,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'injection_default',
    type: ReminderType.injectionReminder,
    title: 'Injection due',
    body: 'Your next injection is due.',
    hour: 9,
    minute: 0,
    daysBefore: 7,
    // DMPA is given every 13 weeks (CDC US SPR 2024). Editable, because other
    // injections run on other intervals.
    everyDays: 91,
    enabled: false,
  ),
  Reminder(
    id: 'water_default',
    type: ReminderType.waterReminder,
    title: 'Water',
    body: 'Time for some water.',
    hour: 9,
    minute: 0,
    everyHours: 3,
    untilHour: 21,
    enabled: false,
  ),
  Reminder(
    id: 'daily_log_reminder_default',
    type: ReminderType.dailyLogReminder,
    title: 'Daily check-in',
    body: 'How was today?',
    hour: 20,
    minute: 0,
    enabled: false,
  ),
  Reminder(
    id: 'breast_check_default',
    type: ReminderType.breastCheckReminder,
    title: 'Breast check',
    body: 'Have a quick look and feel. See a clinician about any change.',
    hour: 10,
    minute: 0,
    enabled: false,
  ),
];

/// What a reminder may say outside the app.
enum ReminderPrivacy {
  /// "You have a reminder." Nothing about a body, a cycle or a medicine.
  discreet,

  /// Nothing on the lock screen at all.
  hidden,

  /// The full words, on the lock screen too.
  full;

  String get label => switch (this) {
    discreet => 'Discreet',
    hidden => 'Hidden',
    full => 'Full text',
  };

  String get explanation => switch (this) {
    discreet =>
      'Notifications say only “You have a reminder.” Reminders you word '
          'yourself appear as you wrote them.',
    hidden =>
      'Nothing shows until you unlock your phone. The text is discreet.',
    full => 'Anyone who can see your lock screen can read your reminders.',
  };
}

/// Settings shared by every reminder.
@immutable
class ReminderSettings {
  const ReminderSettings({
    this.privacy = ReminderPrivacy.discreet,
    this.quietHours = false,
    this.quietFrom = 22 * 60,
    this.quietUntil = 7 * 60,
  });

  final ReminderPrivacy privacy;
  final bool quietHours;

  /// Minutes after midnight.
  final int quietFrom;
  final int quietUntil;

  bool isQuiet(int minuteOfDay) {
    if (!quietHours || quietFrom == quietUntil) return false;
    return quietFrom < quietUntil
        ? minuteOfDay >= quietFrom && minuteOfDay < quietUntil
        : minuteOfDay >= quietFrom || minuteOfDay < quietUntil;
  }

  /// [time] itself, or the end of the quiet hours it falls in.
  DateTime release(DateTime time) {
    final minute = time.hour * 60 + time.minute;
    if (!isQuiet(minute)) return time;
    final nextDay = minute >= quietUntil ? 1 : 0;
    return DateTime(
      time.year,
      time.month,
      time.day + nextDay,
      quietUntil ~/ 60,
      quietUntil % 60,
    );
  }

  ReminderSettings copyWith({
    ReminderPrivacy? privacy,
    bool? quietHours,
    int? quietFrom,
    int? quietUntil,
  }) => ReminderSettings(
    privacy: privacy ?? this.privacy,
    quietHours: quietHours ?? this.quietHours,
    quietFrom: quietFrom ?? this.quietFrom,
    quietUntil: quietUntil ?? this.quietUntil,
  );

  Map<String, dynamic> toJson() => {
    'privacy': privacy.name,
    'quietHours': quietHours,
    'quietFrom': quietFrom,
    'quietUntil': quietUntil,
  };

  /// Unreadable values fall back to the private default, never to full text.
  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    int minute(Object? value, int fallback) =>
        value is int && value >= 0 && value < 24 * 60 ? value : fallback;
    const defaults = ReminderSettings();
    return ReminderSettings(
      privacy:
          ReminderPrivacy.values
              .where((p) => p.name == json['privacy'])
              .firstOrNull ??
          defaults.privacy,
      quietHours: json['quietHours'] == true,
      quietFrom: minute(json['quietFrom'], defaults.quietFrom),
      quietUntil: minute(json['quietUntil'], defaults.quietUntil),
    );
  }
}
