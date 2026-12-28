import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/storage_registry.dart';
import '../../../core/storage/store_cipher.dart';
import '../../../core/storage/web/web_records.dart';
import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'full_backup.dart';

enum RestoreMode {
  /// Adds what is missing and keeps every record already on this phone.
  merge,

  /// Makes this phone match the backup.
  replace,
}

/// The copy taken before a restore.
@immutable
class SafetyCopy {
  const SafetyCopy({required this.takenAt, required this.finished});

  final DateTime takenAt;

  /// False while the restore it protects has not finished.
  final bool finished;
}

@immutable
class BackupStatus {
  const BackupStatus({this.lastAt, this.due = false, this.undo});

  /// The last time a backup file left the app, or null.
  final DateTime? lastAt;

  /// Worth a quiet reminder: there is something to lose, no recent backup, and
  /// it was not put off.
  final bool due;

  /// Set while the last restore can still be undone.
  final SafetyCopy? undo;
}

/// Creates and restores backups. All data goes through SharedPreferences, so
/// the encrypted store covers the safety copy as well.
class FullBackupService {
  const FullBackupService({this.clock = DateTime.now});

  final DateTime Function() clock;

  static const _lastKey = 'cc.backup.last_at';
  static const _snoozeKey = 'cc.backup.snoozed_until';
  static const _safetyKey = 'cc.restore.safety.v1';

  /// Days a restore can be undone. The copy holds health records, so it does
  /// not stay for longer than it is useful.
  static const int undoDays = 7;

  // A browser loses data more easily than a phone, so it asks sooner.
  static bool get _web => WebRecords.instance != null;
  static int get _reminderDays => _web ? 14 : 30;
  static int get _snoozeDays => _web ? 3 : 14;

  // ── Create ────────────────────────────────────────────────────────────────

  Future<FullBackup> create() async {
    final prefs = await SharedPreferences.getInstance();
    return FullBackup(
      exportedAt: clock(),
      covers: {for (final entry in backupKeys) entry.key},
      stores: _read(prefs),
    );
  }

  static Map<String, StoredValue> _read(SharedPreferences prefs) => {
        for (final entry in backupKeys)
          if (prefs.get(entry.key) case final Object value)
            if (typeNameOf(value) case final String type)
              entry.key: (type: type, value: value),
      };

  Future<void> markBackedUp() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastKey, clock().toIso8601String());
    await prefs.remove(_snoozeKey);
  }

  Future<void> snoozeReminder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _snoozeKey,
      addCalendarDays(calendarDay(clock()), _snoozeDays).toIso8601String(),
    );
  }

  static bool _holds(
    SharedPreferences prefs, {
    required int logs,
    required int periods,
  }) {
    try {
      return decodeLogs(prefs.get(dailyLogsKey)).rows.length >= logs ||
          decodePeriods(prefs.get(periodsKey)).rows.length >= periods;
    } catch (_) {
      return false;
    }
  }

  /// Whether anything was logged at all.
  Future<bool> hasRecords() async =>
      _holds(await SharedPreferences.getInstance(), logs: 1, periods: 1);

  Future<BackupStatus> status() async {
    final prefs = await SharedPreferences.getInstance();
    final now = clock();
    final last = DateTime.tryParse(prefs.getString(_lastKey) ?? '');
    final snoozed = DateTime.tryParse(prefs.getString(_snoozeKey) ?? '');

    final recent =
        last != null && calendarDaysBetween(last, now) < _reminderDays;
    final putOff = snoozed != null && now.isBefore(snoozed);
    final safety = _readSafety(prefs);
    return BackupStatus(
      lastAt: last,
      due:
          !recent &&
          !putOff &&
          WebRecords.instance?.lookingAround != true &&
          _holds(prefs, logs: _web ? 3 : 14, periods: _web ? 1 : 2),
      undo: safety == null || !safety.copy.finished ? null : safety.copy,
    );
  }

  // ── Restore ───────────────────────────────────────────────────────────────

  /// Applies [backup] after keeping a copy of what is on the phone now.
  ///
  /// On any failure the phone is put back as it was and the error is thrown.
  /// If the app is closed half way, [finishInterrupted] puts it back on the
  /// next start.
  Future<void> restore(FullBackup backup, RestoreMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final before = _read(prefs);
    await _writeSafety(prefs, before, finished: false);
    try {
      await _apply(prefs, _target(before, backup, mode));
      await _writeSafety(prefs, before, finished: true);
    } catch (_) {
      await _apply(prefs, before);
      await prefs.remove(_safetyKey);
      rethrow;
    }
  }

  static Map<String, StoredValue> _target(
    Map<String, StoredValue> before,
    FullBackup backup,
    RestoreMode mode,
  ) {
    final target = {...before};
    for (final entry in backupKeys) {
      if (!backup.covers.contains(entry.key)) continue;
      final theirs = backup.stores[entry.key];
      final mine = before[entry.key];
      if (mode == RestoreMode.merge) {
        if (theirs == null) continue;
        target[entry.key] = mine == null || mine.type != theirs.type
            ? mine ?? theirs
            : (
                type: mine.type,
                value: mergeValues(entry, mine.value, theirs.value),
              );
      } else if (theirs == null) {
        target.remove(entry.key);
      } else {
        target[entry.key] = theirs;
      }
    }
    // Someone who holds a backup has already been through onboarding. Without
    // this they would be sent back to it, on top of their restored records.
    final raw = target[cyclePreferencesKey]?.value;
    final preferences = raw is String
        ? CyclePreferences.fromJson(jsonDecode(raw) as Map<String, Object?>)
        : const CyclePreferences();
    target[cyclePreferencesKey] = (
      type: 'String',
      value: jsonEncode(
        preferences.copyWith(onboardingCompleted: true).toJson(),
      ),
    );
    return target;
  }

  /// Makes the backed-up stores equal to [target] exactly.
  static Future<void> _apply(
    SharedPreferences prefs,
    Map<String, StoredValue> target,
  ) async {
    for (final entry in backupKeys) {
      final next = target[entry.key];
      final saved = next == null
          ? !prefs.containsKey(entry.key) || await prefs.remove(entry.key)
          : await _set(prefs, entry.key, next);
      if (!saved) {
        throw StateError('CycleCare could not write to this phone.');
      }
    }
  }

  static Future<bool> _set(
    SharedPreferences prefs,
    String key,
    StoredValue stored,
  ) =>
      switch (stored.value) {
        final bool value => prefs.setBool(key, value),
        final int value => prefs.setInt(key, value),
        final double value => prefs.setDouble(key, value),
        final String value => prefs.setString(key, value),
        final List<Object?> value =>
          prefs.setStringList(key, value.cast<String>()),
        _ => Future.value(false),
      };

  // ── Safety copy ───────────────────────────────────────────────────────────

  Future<void> _writeSafety(
    SharedPreferences prefs,
    Map<String, StoredValue> stores, {
    required bool finished,
  }) async {
    final saved = await prefs.setString(
      _safetyKey,
      jsonEncode({
        'takenAt': clock().toIso8601String(),
        'finished': finished,
        'stores': {
          for (final MapEntry(:key, :value) in stores.entries)
            key: {'type': value.type, 'value': value.value},
        },
      }),
    );
    if (!saved) throw StateError('CycleCare could not keep a safety copy.');
  }

  static ({SafetyCopy copy, Map<String, StoredValue> stores})? _readSafety(
    SharedPreferences prefs,
  ) {
    try {
      final json = jsonDecode(prefs.getString(_safetyKey)!)
          as Map<String, Object?>;
      return (
        copy: SafetyCopy(
          takenAt: DateTime.parse(json['takenAt']! as String),
          finished: json['finished']! as bool,
        ),
        stores: {
          for (final MapEntry(:key, :value)
              in (json['stores']! as Map<String, Object?>).entries)
            key: (
              type: (value! as Map)['type'] as String,
              value: typedValue(
                (value as Map)['type'] as String,
                value['value'] as Object,
              ),
            ),
        },
      );
    } catch (_) {
      return null;
    }
  }

  /// Puts the phone back to how it was before the last restore. Records added
  /// since then are lost, and the screen says so first.
  Future<void> undo() async {
    final prefs = await SharedPreferences.getInstance();
    final safety = _readSafety(prefs);
    if (safety == null) throw StateError('There is nothing to undo.');
    await _apply(prefs, safety.stores);
    await prefs.remove(_safetyKey);
  }

  /// Rolls back a restore the app was closed in the middle of, and drops a
  /// safety copy that is past its time. Call before the app reads anything.
  Future<void> finishInterrupted() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_safetyKey)) return;
    final safety = _readSafety(prefs);
    if (safety != null && !safety.copy.finished) {
      await _apply(prefs, safety.stores);
      await prefs.remove(_safetyKey);
    } else if (safety == null ||
        calendarDaysBetween(safety.copy.takenAt, clock()) > undoDays) {
      await prefs.remove(_safetyKey);
    }
  }
}

final fullBackupServiceProvider =
    Provider<FullBackupService>((_) => const FullBackupService());

/// Last backup, whether a reminder is due, and whether a restore can be
/// undone. Read again each time a screen opens, since every new log can change
/// it. Invalidate after a backup, a restore or a postponed reminder.
final backupStatusProvider = FutureProvider.autoDispose<BackupStatus>(
  (ref) => ref.watch(fullBackupServiceProvider).status(),
);
