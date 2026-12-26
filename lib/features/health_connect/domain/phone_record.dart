import '../../../core/utils/calendar_day.dart';

/// What can be read from Health Connect. Each has its own switch and its own
/// permission, named by [permission] in the manifest.
enum PhoneType {
  menstruation('MENSTRUATION'),
  basalTemperature('BASAL_BODY_TEMPERATURE'),
  cervicalMucus('CERVICAL_MUCUS'),
  ovulationTest('OVULATION_TEST'),
  sexualActivity('SEXUAL_ACTIVITY'),
  sleep('SLEEP'),
  steps('STEPS'),
  exercise('EXERCISE'),
  hydration('HYDRATION'),
  weight('WEIGHT'),
  bodyTemperature('BODY_TEMPERATURE');

  const PhoneType(this._name);
  final String _name;

  String get permission => 'android.permission.health.READ_$_name';
}

/// What can be written, only ever from the person's own records.
enum PhoneWrite {
  menstruation('MENSTRUATION'),
  basalTemperature('BASAL_BODY_TEMPERATURE'),
  hydration('HYDRATION');

  const PhoneWrite(this._name);
  final String _name;

  String get permission => 'android.permission.health.WRITE_$_name';
}

/// The kinds of record behind the types. Flow and periods share a permission.
/// Stored by [name]: only ever add to these.
enum PhoneKind {
  flow(PhoneType.menstruation),
  period(PhoneType.menstruation),
  basalTemperature(PhoneType.basalTemperature),
  bodyTemperature(PhoneType.bodyTemperature),
  cervicalMucus(PhoneType.cervicalMucus),
  ovulationTest(PhoneType.ovulationTest),
  sexualActivity(PhoneType.sexualActivity),
  sleep(PhoneType.sleep),
  exercise(PhoneType.exercise),
  hydration(PhoneType.hydration),
  weight(PhoneType.weight);

  const PhoneKind(this.type);
  final PhoneType type;
}

/// One record as Health Connect holds it.
class PhoneRecord {
  const PhoneRecord({
    required this.id,
    required this.kind,
    required this.start,
    int? end,
    this.startOffset,
    int? endOffset,
    this.value = 0,
    this.package = '',
    this.app,
    this.clientId,
  }) : end = end ?? start,
       endOffset = endOffset ?? startOffset;

  /// Given by Health Connect, and what keeps a record from arriving twice.
  final String id;
  final PhoneKind kind;

  /// Milliseconds since 1970 in UTC, so a change of clocks in the middle of a
  /// night does not change how long somebody slept.
  final int start;
  final int end;

  /// Seconds from UTC where the person was. Null when the app did not say.
  final int? startOffset;
  final int? endOffset;

  /// Sleep: milliseconds asleep, without the time awake. Temperature: degrees
  /// Celsius. Weight: kilograms. Water: millilitres. For the rest the number
  /// Health Connect uses for the answer.
  final double value;

  /// The app it came from, and its name when the phone tells us.
  final String package;
  final String? app;

  /// Set by the app that wrote it.
  final String? clientId;

  /// The day it belongs to. A night belongs to the day somebody woke up, which
  /// is how the log asks about it.
  DateTime get day =>
      kind == PhoneKind.sleep ? _day(end, endOffset) : _day(start, startOffset);

  DateTime get firstDay => _day(start, startOffset);

  /// The last day it touches. Something that ends at midnight ended the day
  /// before.
  DateTime get lastDay => end <= start ? firstDay : _day(end - 1, endOffset);

  /// The calendar day at [ms] where the person was, or here when that is not
  /// known.
  static DateTime _day(int ms, int? offset) => calendarDay(
    offset == null
        ? DateTime.fromMillisecondsSinceEpoch(ms)
        : DateTime.fromMillisecondsSinceEpoch(ms + offset * 1000, isUtc: true),
  );

  String get source => app ?? 'Health Connect';

  /// Written by CycleCare, whichever build of it. Never read back as new.
  bool isOwn(String package) =>
      this.package == package ||
      this.package.startsWith('com.lekhanpro.cyclecare') ||
      (clientId?.startsWith('cc-') ?? false);

  /// As the bridge sends it. Null when this version does not know the kind.
  static PhoneRecord? fromBridge(Map<Object?, Object?> map) {
    final kind = PhoneKind.values.asNameMap()[map['kind']];
    final id = map['id'], start = map['start'];
    if (kind == null || id is! String || id.isEmpty || start is! int) {
      return null;
    }
    return PhoneRecord(
      id: id,
      kind: kind,
      start: start,
      end: map['end'] as int?,
      startOffset: map['startOffset'] as int?,
      endOffset: map['endOffset'] as int?,
      value: (map['value'] as num?)?.toDouble() ?? 0,
      package: map['package'] as String? ?? '',
      app: map['app'] as String?,
      clientId: map['clientId'] as String?,
    );
  }

  /// A short list, not a map: somebody who logs every glass of water has
  /// thousands of these.
  List<Object?> toJson() => [
    kind.name,
    start,
    end,
    startOffset,
    endOffset,
    value,
    package,
    app,
  ];

  static PhoneRecord? fromJson(String id, Object? json) {
    if (json is! List || json.length < 8) return null;
    final kind = PhoneKind.values.asNameMap()[json[0]];
    if (kind == null || json[1] is! int || json[2] is! int) return null;
    return PhoneRecord(
      id: id,
      kind: kind,
      start: json[1] as int,
      end: json[2] as int,
      startOffset: json[3] as int?,
      endOffset: json[4] as int?,
      value: (json[5] as num).toDouble(),
      package: json[6] as String,
      app: json[7] as String?,
    );
  }
}

/// The steps of one day, added up by Health Connect so that a watch and a phone
/// in one pocket are not counted twice.
class PhoneSteps {
  const PhoneSteps(this.count, this.source);

  final int count;
  final String source;

  List<Object?> toJson() => [count, source];

  static PhoneSteps? fromJson(Object? json) =>
      json is List && json.length == 2 && json[0] is int && json[1] is String
      ? PhoneSteps(json[0] as int, json[1] as String)
      : null;
}

/// "2026-12-26", the key of a day in every store of this feature.
String dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime? dayOfKey(String key) {
  final day = DateTime.tryParse(key);
  return day == null ? null : calendarDay(day);
}
