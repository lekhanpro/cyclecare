import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/phone_merge.dart';
import '../domain/phone_record.dart';

/// Which switches are on, and where reading left off. Stays on this phone: a
/// restored backup must not start reading or writing by itself.
class PhoneSettings {
  const PhoneSettings({
    this.reading = const {},
    this.writing = const {},
    this.lastRead,
    this.written = const {},
  });

  /// From which day on each type is read, and the token for what changed since.
  final Map<PhoneType, ({DateTime since, String? token})> reading;
  final Set<PhoneWrite> writing;
  final DateTime? lastRead;

  /// What is in Health Connect from us: the id of a record and what it says.
  final Map<String, String> written;

  bool get isOn => reading.isNotEmpty || writing.isNotEmpty;

  PhoneSettings copyWith({
    Map<PhoneType, ({DateTime since, String? token})>? reading,
    Set<PhoneWrite>? writing,
    DateTime? lastRead,
    Map<String, String>? written,
  }) => PhoneSettings(
    reading: reading ?? this.reading,
    writing: writing ?? this.writing,
    lastRead: lastRead ?? this.lastRead,
    written: written ?? this.written,
  );

  Map<String, Object?> toJson() => {
    'reading': {
      for (final MapEntry(:key, :value) in reading.entries)
        key.name: [value.since.toIso8601String(), value.token],
    },
    'writing': [for (final type in writing) type.name],
    'lastRead': lastRead?.toIso8601String(),
    'written': written,
  };

  factory PhoneSettings.fromJson(Map<String, Object?> json) => PhoneSettings(
    reading: {
      for (final MapEntry(:key, :value)
          in (json['reading'] as Map? ?? const {}).entries)
        if (PhoneType.values.asNameMap()[key] case final type?)
          if (value case [final String since, final String? token])
            type: (since: DateTime.parse(since), token: token),
    },
    writing: {
      for (final name in json['writing'] as List? ?? const [])
        ?PhoneWrite.values.asNameMap()[name],
    },
    lastRead: DateTime.tryParse(json['lastRead'] as String? ?? ''),
    written: (json['written'] as Map? ?? const {}).cast<String, String>(),
  );
}

/// The four stores of this feature. All but the settings are records, so they
/// are in a backup, and everything goes when everything is erased.
class PhoneStore {
  const PhoneStore(this._preferences);

  final SharedPreferences _preferences;

  static const settingsKey = 'cc.health_connect.settings.v1';
  static const recordsKey = 'cc.health_connect.records.v1';
  static const marksKey = 'cc.health_connect.marks.v1';
  static const stepsKey = 'cc.health_connect.steps.v1';

  Map<String, Object?> _map(String key) {
    try {
      return (jsonDecode(_preferences.getString(key) ?? '{}') as Map)
          .cast<String, Object?>();
    } catch (_) {
      return const {};
    }
  }

  Future<void> _save(String key, Map<String, Object?> value) async {
    final saved = value.isEmpty
        ? !_preferences.containsKey(key) || await _preferences.remove(key)
        : await _preferences.setString(key, jsonEncode(value));
    if (!saved) throw StateError('CycleCare could not save on this phone.');
  }

  PhoneSettings settings() {
    try {
      return PhoneSettings.fromJson(_map(settingsKey));
    } catch (_) {
      // Reading that cannot be continued is off, never guessed to be on.
      return const PhoneSettings();
    }
  }

  Future<void> saveSettings(PhoneSettings settings) =>
      _save(settingsKey, settings.toJson());

  Map<String, PhoneRecord> records() => {
    for (final MapEntry(:key, :value) in _map(recordsKey).entries)
      key: ?PhoneRecord.fromJson(key, value),
  };

  Future<void> saveRecords(Map<String, PhoneRecord> records) => _save(
    recordsKey,
    {for (final MapEntry(:key, :value) in records.entries) key: value.toJson()},
  );

  Map<String, PhoneMark> marks() => {
    for (final MapEntry(:key, :value) in _map(marksKey).entries)
      if (key.contains('|')) key: ?PhoneMark.fromJson(value),
  };

  Future<void> saveMarks(Map<String, PhoneMark> marks) => _save(marksKey, {
    for (final MapEntry(:key, :value) in marks.entries) key: value.toJson(),
  });

  Map<String, PhoneSteps> steps() => {
    for (final MapEntry(:key, :value) in _map(stepsKey).entries)
      key: ?PhoneSteps.fromJson(value),
  };

  Future<void> saveSteps(Map<String, PhoneSteps> steps) => _save(stepsKey, {
    for (final MapEntry(:key, :value) in steps.entries) key: value.toJson(),
  });
}
