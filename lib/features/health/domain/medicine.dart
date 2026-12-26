import 'package:flutter/foundation.dart' show immutable;

import '../../../core/utils/calendar_day.dart';

/// A medicine the person takes, exactly as they typed it.
///
/// CycleCare keeps the record. It never suggests a dose, an interval or what
/// to do about a missed one: that belongs to the label and to a pharmacist.
@immutable
class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    this.dose,
    this.days = everyDay,
    this.reminderId,
  });

  static const Set<int> everyDay = {1, 2, 3, 4, 5, 6, 7};
  static const int nameMaxLength = 80;
  static const int doseMaxLength = 80;

  final String id;
  final String name;

  /// Free text from the label, "14 mg" or "half a tablet". Never read as a
  /// number.
  final String? dose;

  /// Weekdays it is taken on, Monday 1 to Sunday 7. Empty means only when it
  /// is needed.
  final Set<int> days;

  /// The reminder that belongs to it, if one was ever set.
  final String? reminderId;

  bool get whenNeeded => days.isEmpty;
  bool isDueOn(DateTime day) => days.contains(day.weekday);

  static const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// "Every day", "Mon, Wed, Fri" or "When needed".
  String get daysLabel => whenNeeded
      ? 'When needed'
      : days.length == 7
      ? 'Every day'
      : [for (final d in days.toList()..sort()) _short[d - 1]].join(', ');

  Medicine copyWith({
    String? name,
    Object? dose = _keep,
    Set<int>? days,
    Object? reminderId = _keep,
  }) => Medicine(
    id: id,
    name: name ?? this.name,
    dose: dose == _keep ? this.dose : dose as String?,
    days: days ?? this.days,
    reminderId: reminderId == _keep ? this.reminderId : reminderId as String?,
  );

  static const Object _keep = Object();

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (dose != null) 'dose': dose,
    'days': days.toList()..sort(),
    if (reminderId != null) 'reminderId': reminderId,
  };

  static Medicine? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
      return null;
    }
    final days = json['days'];
    return Medicine(
      id: id,
      name: name,
      dose: json['dose'] is String ? json['dose']! as String : null,
      days: days is List
          ? {
              for (final d in days)
                if (d is int && d >= 1 && d <= 7) d,
            }
          : everyDay,
      reminderId: json['reminderId'] is String
          ? json['reminderId']! as String
          : null,
    );
  }
}

/// One medicine marked as taken on one day, with the name and dose it had that
/// day. Renaming or removing the medicine later never rewrites the record.
@immutable
class MedicineDose {
  const MedicineDose({
    required this.day,
    required this.medicineId,
    required this.name,
    this.dose,
  });

  MedicineDose.of(Medicine medicine, DateTime day)
    : this(
        day: calendarDay(day),
        medicineId: medicine.id,
        name: medicine.name,
        dose: medicine.dose,
      );

  final DateTime day;
  final String medicineId;
  final String name;
  final String? dose;

  /// "Iron, 14 mg".
  String get label => dose == null ? name : '$name, $dose';
}

/// Doses by day, stored as `{"2026-12-26": [{id, name, dose}]}`.
///
/// One entry for each day, so a merged backup adds the days this phone does
/// not have and leaves the others alone.
class MedicineDays {
  const MedicineDays([this.byDay = const {}]);

  final Map<String, List<MedicineDose>> byDay;

  static String keyOf(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  bool isTaken(String medicineId, DateTime day) =>
      byDay[keyOf(day)]?.any((d) => d.medicineId == medicineId) ?? false;

  /// Oldest day first.
  List<MedicineDose> get all => [
    for (final key in byDay.keys.toList()..sort()) ...byDay[key]!,
  ];

  /// With [medicine] marked on [day], or the mark taken away.
  MedicineDays mark(Medicine medicine, DateTime day, {required bool taken}) {
    final key = keyOf(day);
    final rest = [
      for (final d in byDay[key] ?? const <MedicineDose>[])
        if (d.medicineId != medicine.id) d,
    ];
    final next = {...byDay}..remove(key);
    final doses = [...rest, if (taken) MedicineDose.of(medicine, day)];
    if (doses.isNotEmpty) next[key] = doses;
    return MedicineDays(next);
  }

  Map<String, Object?> toJson() => {
    for (final MapEntry(:key, :value) in byDay.entries)
      key: [
        for (final d in value)
          {
            'id': d.medicineId,
            'name': d.name,
            if (d.dose != null) 'dose': d.dose,
          },
      ],
  };

  /// Skips anything it cannot read instead of failing the whole record.
  factory MedicineDays.fromJson(Object? json) {
    if (json is! Map) return const MedicineDays();
    final out = <String, List<MedicineDose>>{};
    for (final MapEntry(:key, :value) in json.entries) {
      final day = DateTime.tryParse('$key');
      if (day == null || value is! List) continue;
      final doses = [
        for (final row in value)
          if (row is Map && row['id'] is String && row['name'] is String)
            MedicineDose(
              day: calendarDay(day),
              medicineId: row['id'] as String,
              name: row['name'] as String,
              dose: row['dose'] is String ? row['dose'] as String : null,
            ),
      ];
      if (doses.isNotEmpty) out[keyOf(day)] = doses;
    }
    return MedicineDays(out);
  }
}
