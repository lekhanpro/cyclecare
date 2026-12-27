import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/date_helpers.dart';
import '../domain/cycle_models.dart';
import '../domain/period_editing.dart';

/// Storage keys added in 3.0. Backup, erase and export use this list.
abstract final class TrackingKeys {
  /// Records that could not be read, kept exactly as stored.
  static const quarantine = 'cc.tracking.quarantine.v1';

  /// Period starts merged on load, with the originals.
  static const periodMerges = 'cc.tracking.period_merges.v1';

  /// The last estimate shown and why it changed. Rebuilt when missing.
  static const estimate = 'cc.tracking.estimate.v1';

  /// The day the person last answered "not yet" to a late period.
  static const notYet = 'cc.tracking.not_yet.v1';

  static const all = [quarantine, periodMerges, estimate, notYet];
}

/// A record the app could not read. Never deleted, only set aside.
class QuarantinedRecord {
  const QuarantinedRecord({
    required this.kind,
    required this.raw,
    required this.reason,
  });

  /// 'period', 'log', 'preferences', or one of them with '-list' when the
  /// whole stored value was unreadable.
  final String kind;

  /// The stored JSON, unchanged.
  final String raw;
  final String reason;

  Map<String, Object?> toJson() => {'kind': kind, 'raw': raw, 'reason': reason};

  factory QuarantinedRecord.fromJson(Map<String, Object?> json) =>
      QuarantinedRecord(
        kind: json['kind'] as String,
        raw: json['raw'] as String,
        reason: json['reason'] as String? ?? '',
      );
}

/// Merges made on load, and whether the person has seen them.
class PeriodMergeRecord {
  const PeriodMergeRecord({
    this.merges = const [],
    this.seen = true,
    this.keepApart = const {},
  });

  final List<PeriodMerge> merges;
  final bool seen;

  /// Period ids the person asked to keep separate. Never merged again.
  final Set<String> keepApart;

  Map<String, Object?> toJson() => {
    'merges': [for (final merge in merges) merge.toJson()],
    'seen': seen,
    'keepApart': keepApart.toList(),
  };
}

class CycleRepository {
  CycleRepository(this._preferences);

  final SharedPreferences _preferences;

  static const _periodsKey = 'cyclecare.periods.v1';
  static const _logsKey = 'cyclecare.daily_logs.v1';
  static const _preferencesKey = 'cyclecare.preferences.v1';

  // Decoding years of logs on every write would be felt, so the last decode is
  // kept for as long as the stored text is the same.
  String? _logsRaw;
  _Decoded<DailyLog>? _logs;
  String? _periodsRaw;
  _Decoded<CycleEvent>? _periods;

  static final _encodedLogs = Expando<String>();

  static String _encodeLog(DailyLog log) =>
      _encodedLogs[log] ??= jsonEncode(log.toJson());

  _Decoded<CycleEvent> _readPeriods() {
    final raw = _preferences.getString(_periodsKey);
    if (_periods == null || raw != _periodsRaw) {
      _periods = _decode(raw, 'period', CycleEvent.fromJson);
      _periodsRaw = raw;
    }
    return _periods!;
  }

  _Decoded<DailyLog> _readLogs() {
    final raw = _preferences.getString(_logsKey);
    if (_logs == null || raw != _logsRaw) {
      _logs = _decode(raw, 'log', DailyLog.fromJson);
      _logsRaw = raw;
    }
    return _logs!;
  }

  /// Every readable period. Unreadable rows are skipped, see [quarantineDamaged].
  List<CycleEvent> loadPeriods() => _readPeriods().rows;

  Future<void> savePeriods(List<CycleEvent> periods) async {
    await quarantineDamaged();
    final raw = jsonEncode([for (final period in periods) period.toJson()]);
    await _setString(_periodsKey, raw);
    _periods = _Decoded(List.unmodifiable(periods), const []);
    _periodsRaw = raw;
  }

  /// Every readable log. Unreadable rows are skipped, see [quarantineDamaged].
  List<DailyLog> loadLogs() => _readLogs().rows;

  Future<void> saveLogs(List<DailyLog> logs) async {
    await quarantineDamaged();
    // A save changes one day, so every other day reuses its encoded text.
    final raw = '[${logs.map(_encodeLog).join(',')}]';
    await _setString(_logsKey, raw);
    _logs = _Decoded(List.unmodifiable(logs), const []);
    _logsRaw = raw;
  }

  CyclePreferences loadPreferences() => _readPreferences().$1;

  (CyclePreferences, QuarantinedRecord?) _readPreferences() {
    final raw = _preferences.getString(_preferencesKey);
    if (raw == null) return (const CyclePreferences(), null);
    try {
      return (
        CyclePreferences.fromJson(jsonDecode(raw) as Map<String, Object?>),
        null,
      );
    } catch (error) {
      // Someone with stored preferences finished onboarding. Falling back to
      // the defaults must not send them through it again.
      return (
        const CyclePreferences(onboardingCompleted: true),
        QuarantinedRecord(kind: 'preferences', raw: raw, reason: _why(error)),
      );
    }
  }

  Future<void> savePreferences(CyclePreferences preferences) async {
    await quarantineDamaged();
    await _setString(_preferencesKey, jsonEncode(preferences.toJson()));
  }

  // ── Damaged records ───────────────────────────────────────────────────────

  /// Copies unreadable rows aside before anything is written over them, and
  /// brings back rows an older version could not read but this one can.
  ///
  /// Returns every record still set aside.
  Future<List<QuarantinedRecord>> quarantineDamaged() async {
    final stored = loadQuarantined();
    final kept = [...stored];
    final known = {for (final record in stored) '${record.kind} ${record.raw}'};
    for (final record in [
      ..._readPeriods().damaged,
      ..._readLogs().damaged,
      if (_readPreferences().$2 case final record?) record,
    ]) {
      if (known.add('${record.kind} ${record.raw}')) kept.add(record);
    }
    if (kept.length != stored.length) await _saveQuarantined(kept);
    return kept;
  }

  /// Retries every quarantined row, for example after an app update. Readable
  /// ones return to the records unless that day or id has been used since.
  Future<List<QuarantinedRecord>> recoverQuarantined() async {
    final stored = await quarantineDamaged();
    if (stored.isEmpty) return stored;
    final periods = [...loadPeriods()];
    final logs = [...loadLogs()];
    final left = <QuarantinedRecord>[];
    var periodsChanged = false;
    var logsChanged = false;
    for (final record in stored) {
      if (record.kind != 'period' && record.kind != 'log') {
        left.add(record);
        continue;
      }
      try {
        final json = jsonDecode(record.raw) as Map<String, Object?>;
        if (record.kind == 'period') {
          final event = CycleEvent.fromJson(json);
          final existing = periods.where((p) => p.id == event.id).firstOrNull;
          if (existing != null) {
            if (jsonEncode(existing.toJson()) != jsonEncode(event.toJson())) {
              left.add(record);
            }
            continue;
          }
          periods.add(event);
          periodsChanged = true;
        } else {
          final log = DailyLog.fromJson(json);
          final existing = logs
              .where((other) => isSameDate(other.date, log.date))
              .firstOrNull;
          if (existing != null) {
            if (_encodeLog(existing) != _encodeLog(log)) left.add(record);
            continue;
          }
          logs.add(log);
          logsChanged = true;
        }
      } catch (_) {
        left.add(record);
      }
    }
    if (periodsChanged) await savePeriods(periods);
    if (logsChanged) await saveLogs(logs);
    if (left.length != stored.length) await _saveQuarantined(left);
    return left;
  }

  List<QuarantinedRecord> loadQuarantined() {
    final raw = _preferences.getString(TrackingKeys.quarantine);
    if (raw == null) return const [];
    try {
      return [
        for (final item in jsonDecode(raw) as List)
          QuarantinedRecord.fromJson((item as Map).cast<String, Object?>()),
      ];
    } catch (error) {
      return [
        QuarantinedRecord(kind: 'quarantine', raw: raw, reason: _why(error)),
      ];
    }
  }

  Future<void> _saveQuarantined(List<QuarantinedRecord> records) => _setString(
    TrackingKeys.quarantine,
    jsonEncode([for (final record in records) record.toJson()]),
  );

  // ── Merge record, estimate, "not yet" ─────────────────────────────────────

  PeriodMergeRecord loadPeriodMerges() {
    final json = _readMap(TrackingKeys.periodMerges);
    if (json == null) return const PeriodMergeRecord();
    try {
      return PeriodMergeRecord(
        merges: [
          for (final item in json['merges'] as List)
            PeriodMerge.fromJson((item as Map).cast<String, Object?>()),
        ],
        seen: json['seen'] as bool? ?? true,
        keepApart: {...(json['keepApart'] as List? ?? const []).cast<String>()},
      );
    } catch (_) {
      return const PeriodMergeRecord();
    }
  }

  Future<void> savePeriodMerges(PeriodMergeRecord record) =>
      _setString(TrackingKeys.periodMerges, jsonEncode(record.toJson()));

  Map<String, Object?>? loadEstimate() => _readMap(TrackingKeys.estimate);

  Future<void> saveEstimate(Map<String, Object?> value) =>
      _setString(TrackingKeys.estimate, jsonEncode(value));

  DateTime? loadNotYet() =>
      DateTime.tryParse(_preferences.getString(TrackingKeys.notYet) ?? '');

  Future<void> saveNotYet(DateTime day) =>
      _setString(TrackingKeys.notYet, day.toIso8601String());

  Map<String, Object?>? _readMap(String key) {
    final raw = _preferences.getString(key);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _setString(String key, String value) async {
    final saved = await _preferences.setString(key, value);
    if (!saved) {
      throw StateError('CycleCare could not save data on this device.');
    }
  }

  Future<String> exportJson() async {
    final unreadable = await quarantineDamaged();
    return const JsonEncoder.withIndent('  ').convert({
      'format': CycleBackupFormat.identifier,
      'version': CycleBackupFormat.currentVersion,
      'periods': loadPeriods().map((period) => period.toJson()).toList(),
      'dailyLogs': loadLogs().map((log) => log.toJson()).toList(),
      'preferences': loadPreferences().toJson(),
      // Raw text of anything this version could not read, so it is never lost.
      if (unreadable.isNotEmpty)
        'unreadable': [for (final record in unreadable) record.toJson()],
      'exportedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteAll() async {
    await _preferences.remove(_periodsKey);
    await _preferences.remove(_logsKey);
    await _preferences.remove(_preferencesKey);
    for (final key in TrackingKeys.all) {
      await _preferences.remove(key);
    }
  }
}

class _Decoded<T> {
  const _Decoded(this.rows, this.damaged);
  final List<T> rows;
  final List<QuarantinedRecord> damaged;
}

/// Reads a stored list row by row, so one bad row cannot hide the rest.
_Decoded<T> _decode<T>(
  String? raw,
  String kind,
  T Function(Map<String, Object?>) read,
) {
  if (raw == null) return _Decoded(List<T>.unmodifiable(const []), const []);
  final List<dynamic> items;
  try {
    items = jsonDecode(raw) as List<dynamic>;
  } catch (error) {
    return _Decoded(List<T>.unmodifiable(const []), [
      QuarantinedRecord(kind: '$kind-list', raw: raw, reason: _why(error)),
    ]);
  }
  final rows = <T>[];
  final damaged = <QuarantinedRecord>[];
  for (final item in items) {
    try {
      rows.add(read((item as Map).cast<String, Object?>()));
    } catch (error) {
      damaged.add(
        QuarantinedRecord(
          kind: kind,
          raw: jsonEncode(item),
          reason: _why(error),
        ),
      );
    }
  }
  return _Decoded(List.unmodifiable(rows), damaged);
}

/// The kind of failure only. The message can quote health data.
String _why(Object error) => '${error.runtimeType}';
