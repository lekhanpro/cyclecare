import 'package:flutter/foundation.dart';

import '../../tracking/domain/log_symbols.g.dart';
import '../../tracking/domain/tracking_options.dart';

/// Things people try for pain. 'Medicine' is deliberately not a product or a
/// dose: the app records whether pain was lower afterwards, nothing more.
const reliefOptions = <String>[
  'Heat',
  'Rest',
  'Gentle movement',
  'Stretching',
  'Medicine',
  'TENS machine',
  'Other',
];

/// Places offered in the diary: the daily log's list plus two that matter for
/// pelvic pain. Older entries keep whatever they stored.
const diaryLocationOptions = <String>[
  'Lower belly',
  'Lower back',
  'Pelvis',
  'Thighs',
  'Head',
  'Breasts',
  'Joints',
  'Digestive',
  'Other',
];

/// By `AppSymbol` name.
String? painPlaceSymbol(String place) => switch (place) {
  'Pelvis' => 'pelvic_discomfort',
  'Digestive' => 'stomach_pain',
  'Thighs' => 'thigh_pain',
  _ => logSymbols['painLocation|$place'],
};

String painLevelSymbol(int level) => logSymbols['painLevel|$level']!;

String? reliefSymbol(String remedy) => switch (remedy) {
  'Heat' => 'heat_pad',
  'Rest' => 'resting',
  'Gentle movement' => 'gentle_movement',
  'Stretching' => 'stretching',
  'Medicine' => 'medicine',
  'TENS machine' => 'tens_machine',
  'Other' => 'care_other',
  _ => null,
};

/// One use of something for pain, with the level before and, once it has been
/// answered, after.
@immutable
class ReliefUse {
  const ReliefUse({required this.remedy, required this.before, this.after});

  static ReliefUse? tryParse(Object? json) {
    if (json is! Map) return null;
    final remedy = json['remedy'], before = json['before'];
    if (remedy is! String || before is! num) return null;
    return ReliefUse(
      remedy: remedy,
      before: before.toInt(),
      after: (json['after'] as num?)?.toInt(),
    );
  }

  final String remedy;
  final int before;

  /// 0 to 10, about 1 to 2 hours later. Null until answered.
  final int? after;

  Map<String, Object?> toJson() => {
    'remedy': remedy,
    'before': before,
    'after': after,
  };
}

/// One dated pain record.
@immutable
class PainEntry {
  const PainEntry({
    required this.id,
    required this.date,
    required this.severity,
    this.locations = const [],
    this.notes = '',
    this.painInterference,
    this.contexts = const [],
    this.relief = const [],
  });

  /// Throws [FormatException] without a usable date: a guessed date would put
  /// the pain on the wrong cycle day.
  factory PainEntry.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) => [
      for (final value in (json[key] as List<dynamic>? ?? const [])) '$value',
    ];
    return PainEntry(
      id: json['id'] as String? ?? '',
      date: DateTime.parse(json['date'] as String? ?? ''),
      severity: (json['severity'] as num?)?.toInt() ?? 0,
      locations: strings('locations'),
      notes: json['notes'] as String? ?? '',
      painInterference: json['painInterference'] as String?,
      contexts: strings('contexts'),
      relief: [
        for (final use in (json['relief'] as List<dynamic>? ?? const []))
          ?ReliefUse.tryParse(use),
      ],
    );
  }

  final String id;
  final DateTime date;

  /// 1 to 10, matching the severity control everywhere else in the app.
  final int severity;
  final List<String> locations;
  final String notes;

  /// Optional activity impact. Null means not logged, not no interference.
  final String? painInterference;

  /// What the pain came with. Private: see `DailyLog.painContexts`.
  final List<String> contexts;
  final List<ReliefUse> relief;

  bool get isValid =>
      id.isNotEmpty &&
      severity >= 1 &&
      severity <= 10 &&
      (painInterference == null ||
          painInterferenceOptions.contains(painInterference)) &&
      contexts.every(painContextOptions.contains) &&
      relief.every(
        (use) =>
            reliefOptions.contains(use.remedy) &&
            (use.after == null || (use.after! >= 0 && use.after! <= 10)),
      );

  PainEntry copyWith({List<ReliefUse>? relief}) => PainEntry(
    id: id,
    date: date,
    severity: severity,
    locations: locations,
    notes: notes,
    painInterference: painInterference,
    contexts: contexts,
    relief: relief ?? this.relief,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'severity': severity,
    'locations': locations,
    'notes': notes,
    'painInterference': painInterference,
    'contexts': contexts,
    'relief': [for (final use in relief) use.toJson()],
  };
}
