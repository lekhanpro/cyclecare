import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart';

import '../../../core/services/secret_hasher.dart';
import '../../../core/storage/storage_registry.dart';
import '../../../core/storage/store_cipher.dart';
import '../../../core/utils/calendar_day.dart';
import '../../system/domain/app_look.dart';
import '../../tracking/domain/cycle_models.dart';
import 'backup_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The .cyclecare backup file
//
// One JSON object. Without a passphrase it is readable text:
//   { format, version: 2, encrypted: false, exportedAt,
//     stores: { key: { type, value } } }
// With one, `stores` and `exportedAt` move inside `data`: gzip, then
// AES-256-GCM with a key from Argon2id. The header is authenticated, so its
// cost numbers cannot be changed without the file failing to open.
//
// The format name is the one version 1 used. An older app that is given this
// file therefore answers "made by a newer version" instead of guessing.
// ─────────────────────────────────────────────────────────────────────────────

typedef StoredValue = ({String type, Object value});

@immutable
class FullBackup {
  const FullBackup({
    required this.stores,
    required this.covers,
    this.exportedAt,
    this.unreadableRows = 0,
  });

  /// Reads the three stores a version 1 export held.
  factory FullBackup.fromLegacy(BackupPreview preview) => FullBackup(
        exportedAt: preview.exportedAt,
        covers: {
          periodsKey,
          dailyLogsKey,
          if (preview.preferences != null) cyclePreferencesKey,
        },
        stores: {
          periodsKey: _json([for (final p in preview.periods) p.toJson()]),
          dailyLogsKey: _json([for (final l in preview.logs) l.toJson()]),
          if (preview.preferences case final preferences?)
            cyclePreferencesKey: _json(preferences.toJson()),
        },
      );

  static const int version = 2;

  /// Largest file accepted, and largest text it may unpack to.
  static const int maxBytes = 64 * 1024 * 1024;

  final Map<String, StoredValue> stores;

  /// The keys this backup speaks for. A key in here without a value was empty
  /// when the backup was made. A version 1 export covers three stores only, so
  /// restoring it leaves everything else alone.
  final Set<String> covers;

  final DateTime? exportedAt;

  /// Period or log rows that could not be read and are left out.
  final int unreadableRows;

  Object? operator [](String key) => stores[key]?.value;
}

/// One line of the preview: "Pain diary, 12".
typedef BackupSection = ({String label, int? count});

@immutable
class BackupContents {
  const BackupContents({
    required this.periods,
    required this.logs,
    required this.others,
    required this.hasSettings,
    this.first,
    this.last,
  });

  factory BackupContents.of(FullBackup backup) {
    final periods = decodePeriods(backup[periodsKey]).rows;
    final logs = decodeLogs(backup[dailyLogsKey]).rows;
    final days = [
      for (final period in periods) period.startDate,
      for (final log in logs) log.date,
    ]..sort();
    final others = <BackupSection>[];
    var settings = false;
    for (final entry in backupKeys) {
      final value = backup[entry.key];
      if (value == null ||
          entry.key == periodsKey ||
          entry.key == dailyLogsKey) {
        continue;
      }
      final label = entry.label;
      if (label == null) {
        settings = true;
        continue;
      }
      final count = _countOf(entry, value);
      if (count != 0) others.add((label: label, count: count));
    }
    return BackupContents(
      periods: periods.length,
      logs: logs.length,
      others: others,
      hasSettings: settings,
      first: days.isEmpty ? null : days.first,
      last: days.isEmpty ? null : days.last,
    );
  }

  final int periods;
  final int logs;
  final List<BackupSection> others;
  final bool hasSettings;
  final DateTime? first;
  final DateTime? last;

  bool get isEmpty => periods == 0 && logs == 0 && others.isEmpty;

  /// Null when the store is a single thing rather than a list.
  static int? _countOf(StorageKey entry, Object value) {
    if (value is List) return value.length;
    switch (entry.merge) {
      case MergeRule.rowsById:
        return _rows(jsonDecode(value as String)).length;
      case MergeRule.nestedRowsById:
        final map = jsonDecode(value as String);
        return map is Map ? _rows(map[entry.rowsField]).length : 0;
      case MergeRule.mapEntries:
        final map = jsonDecode(value as String);
        return map is Map ? map.length : 0;
      default:
        return null;
    }
  }

  static List<Object?> _rows(Object? value) => value is List ? value : const [];
}

sealed class BackupOpening {
  const BackupOpening();
}

final class BackupOpened extends BackupOpening {
  const BackupOpened(this.backup);

  final FullBackup backup;
}

/// The file is encrypted. [wrong] is true when a passphrase was tried.
final class BackupLocked extends BackupOpening {
  const BackupLocked({this.wrong = false});

  final bool wrong;
}

final class BackupRefused extends BackupOpening {
  const BackupRefused(this.reason);

  /// Shown to the person as it is.
  final String reason;
}

class BackupFile {
  BackupFile._();

  static const int minPassphraseLength = 8;
  static const String extension = 'cyclecare';

  /// Follows the name on the app's icon. Any name opens again: a backup is known
  /// by what is in it.
  static String nameFor(DateTime day) {
    final look = CurrentLook.value;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${look.fileName}-${day.year}-${two(day.month)}-${two(day.day)}'
        '.${look.discreet ? 'backup' : extension}';
  }

  // ── Writing ───────────────────────────────────────────────────────────────

  static Future<Uint8List> encode(
    FullBackup backup, {
    String? passphrase,
    Argon2Cost cost = Argon2Cost.standard,
  }) {
    final body = {
      'exportedAt': backup.exportedAt?.toIso8601String(),
      'stores': {
        for (final MapEntry(:key, :value) in backup.stores.entries)
          key: {'type': value.type, 'value': value.value},
      },
    };
    return Isolate.run(() async {
      if (passphrase == null) {
        return utf8.encode(
          const JsonEncoder.withIndent(' ').convert({
            'format': CycleBackupFormat.identifier,
            'version': FullBackup.version,
            'encrypted': false,
            ...body,
          }),
        );
      }
      return _seal(
        gzip.encode(utf8.encode(jsonEncode(body))),
        passphrase,
        cost,
      );
    });
  }

  /// Seals [packed] as it is, so a test can build a hostile file.
  @visibleForTesting
  static Future<Uint8List> encodeRawForTest(
    List<int> packed, {
    required String passphrase,
    required Argon2Cost cost,
  }) =>
      _seal(packed, passphrase, cost);

  static Future<Uint8List> _seal(
    List<int> packed,
    String passphrase,
    Argon2Cost cost,
  ) async {
    final salt = StoreCipher.randomBytes(16);
    final nonce = StoreCipher.randomBytes(12);
    final box = await DartAesGcm.with256bits().encrypt(
      packed,
      secretKey: SecretKey(await deriveArgon2id(passphrase, salt, cost: cost)),
      nonce: nonce,
      aad: _header(salt, cost),
    );
    return utf8.encode(
      const JsonEncoder.withIndent(' ').convert({
        'format': CycleBackupFormat.identifier,
        'version': FullBackup.version,
        'encrypted': true,
        'kdf': {
          'name': 'argon2id',
          'memory': cost.memory,
          'iterations': cost.iterations,
          'parallelism': cost.parallelism,
          'salt': base64.encode(salt),
        },
        'nonce': base64.encode(nonce),
        'data': base64.encode([...box.cipherText, ...box.mac.bytes]),
      }),
    );
  }

  static List<int> _header(List<int> salt, Argon2Cost cost) => utf8.encode(
        '${CycleBackupFormat.identifier}|${FullBackup.version}|argon2id|'
        '${cost.memory}|${cost.iterations}|${cost.parallelism}|'
        '${base64.encode(salt)}',
      );

  // ── Reading ───────────────────────────────────────────────────────────────

  /// Reads any CycleCare backup: this format, encrypted or not, and the JSON
  /// text exported by versions up to 2.4. Never throws.
  static Future<BackupOpening> open(
    Uint8List bytes, {
    String? passphrase,
  }) async {
    if (bytes.length > FullBackup.maxBytes) {
      return const BackupRefused('This file is too large to be a backup.');
    }
    return Isolate.run(() => _open(bytes, passphrase));
  }

  static Future<BackupOpening> _open(
    Uint8List bytes,
    String? passphrase,
  ) async {
    const notABackup = BackupRefused(
      'This is not a CycleCare backup, or it was cut short.',
    );
    final String text;
    final Object? decoded;
    try {
      text = utf8.decode(bytes).trim().replaceFirst('\u{FEFF}', '');
      if (text.isEmpty) return const BackupRefused('There is nothing in it.');
      decoded = jsonDecode(text);
    } on FormatException {
      return notABackup;
    }
    if (decoded is! Map<String, Object?>) return notABackup;

    final version = decoded['version'];
    if (decoded['format'] == CycleBackupFormat.identifier && version is int) {
      if (version > FullBackup.version) {
        return const BackupRefused(
          'This backup was made by a newer version of CycleCare. Update the '
          'app, then restore it.',
        );
      }
      if (version == FullBackup.version) {
        return _openCurrent(decoded, passphrase);
      }
    }
    return _openLegacy(text);
  }

  static BackupOpening _openLegacy(String text) =>
      switch (const BackupService().inspect(text)) {
        BackupRejected(:final reason) => BackupRefused(reason),
        BackupReady(:final preview) =>
          BackupOpened(FullBackup.fromLegacy(preview)),
      };

  static Future<BackupOpening> _openCurrent(
    Map<String, Object?> envelope,
    String? passphrase,
  ) async {
    if (envelope['encrypted'] != true) return _readBody(envelope);
    if (passphrase == null) return const BackupLocked();
    try {
      final kdf = envelope['kdf']! as Map<String, Object?>;
      final cost = Argon2Cost(
        memory: kdf['memory']! as int,
        iterations: kdf['iterations']! as int,
        parallelism: kdf['parallelism']! as int,
      );
      if (kdf['name'] != 'argon2id' || !cost.acceptable) {
        return const BackupRefused('This backup uses settings CycleCare '
            'does not accept.');
      }
      final salt = base64.decode(kdf['salt']! as String);
      final data = base64.decode(envelope['data']! as String);
      final split = data.length - 16;
      final clear = await DartAesGcm.with256bits().decrypt(
        SecretBox(
          data.sublist(0, split),
          nonce: base64.decode(envelope['nonce']! as String),
          mac: Mac(data.sublist(split)),
        ),
        secretKey:
            SecretKey(await deriveArgon2id(passphrase, salt, cost: cost)),
        aad: _header(salt, cost),
      );
      return _readBody(
        jsonDecode(utf8.decode(_unzip(clear))) as Map<String, Object?>,
      );
    } on SecretBoxAuthenticationError {
      return const BackupLocked(wrong: true);
    } catch (_) {
      return const BackupRefused('This backup is damaged and cannot be read.');
    }
  }

  /// Unpacks with a limit, so a small crafted file cannot fill the memory.
  static List<int> _unzip(List<int> data) {
    final out = BytesBuilder(copy: false);
    final sink = gzip.decoder.startChunkedConversion(_Limited(out));
    const step = 64 * 1024;
    for (var i = 0; i < data.length; i += step) {
      sink.add(data.sublist(i, min(i + step, data.length)));
    }
    sink.close();
    return out.takeBytes();
  }

  static BackupOpening _readBody(Map<String, Object?> body) {
    final rawStores = body['stores'];
    if (rawStores is! Map<String, Object?>) {
      return const BackupRefused('This backup has no records in it.');
    }
    final stores = <String, StoredValue>{};
    var unreadable = 0;
    for (final entry in backupKeys) {
      // Anything else in the file, such as a lock setting someone added by
      // hand, is never looked at.
      final raw = rawStores[entry.key];
      if (raw == null) continue;
      try {
        raw as Map<String, Object?>;
        final type = raw['type']! as String;
        var value = typedValue(type, raw['value']!);
        if (entry.key == periodsKey) {
          final read = decodePeriods(value);
          unreadable += read.unreadable;
          value = jsonEncode([for (final row in read.rows) row.toJson()]);
        } else if (entry.key == dailyLogsKey) {
          final read = decodeLogs(value);
          if (read.newer) {
            return const BackupRefused(
              'A daily log in this backup was made by a newer version of '
              'CycleCare. Update the app, then restore it.',
            );
          }
          unreadable += read.unreadable;
          value = jsonEncode([for (final row in read.rows) row.toJson()]);
        } else if (entry.key == cyclePreferencesKey) {
          CyclePreferences.fromJson(
            jsonDecode(value as String) as Map<String, Object?>,
          );
        } else if (entry.json) {
          jsonDecode(value as String);
        }
        stores[entry.key] = (type: type, value: value);
      } catch (_) {
        return BackupRefused(
          '${entry.label ?? 'A setting'} in this backup cannot be read. '
          'Nothing was restored.',
        );
      }
    }
    final exportedAt = body['exportedAt'];
    return BackupOpened(
      FullBackup(
        stores: stores,
        covers: {for (final entry in backupKeys) entry.key},
        exportedAt:
            exportedAt is String ? DateTime.tryParse(exportedAt) : null,
        unreadableRows: unreadable,
      ),
    );
  }
}

StoredValue _json(Object? value) => (type: 'String', value: jsonEncode(value));

class _Limited implements Sink<List<int>> {
  _Limited(this._out);

  final BytesBuilder _out;

  @override
  void add(List<int> data) {
    if (_out.length + data.length > FullBackup.maxBytes) {
      throw const FormatException('Too large');
    }
    _out.add(data);
  }

  @override
  void close() {}
}

typedef DecodedRows<T> = ({List<T> rows, int unreadable, bool newer});

/// Reads a stored period list, skipping rows that do not parse.
DecodedRows<CycleEvent> decodePeriods(Object? raw) =>
    _decodeRows(raw, CycleEvent.fromJson);

DecodedRows<DailyLog> decodeLogs(Object? raw) => _decodeRows(raw, DailyLog.fromJson);

DecodedRows<T> _decodeRows<T>(
  Object? raw,
  T Function(Map<String, Object?> json) parse,
) {
  final rows = <T>[];
  var unreadable = 0;
  var newer = false;
  if (raw is! String) return (rows: rows, unreadable: 0, newer: false);
  for (final row in jsonDecode(raw) as List) {
    try {
      row as Map<String, Object?>;
      final schema = row['schema'];
      if (T == DailyLog && schema is int && schema > DailyLog.schemaVersion) {
        newer = true;
      }
      rows.add(parse(row));
    } catch (_) {
      unreadable++;
    }
  }
  return (rows: rows, unreadable: unreadable, newer: newer);
}

// ── Merging ─────────────────────────────────────────────────────────────────

/// Adds what [theirs] has and [mine] does not. Never changes a record that is
/// already on this phone. Returns [mine] itself when nothing is new.
Object mergeValues(StorageKey entry, Object mine, Object theirs) {
  switch (entry.merge) {
    case MergeRule.keepMine:
      return mine;
    case MergeRule.textSet:
      if (mine is! List || theirs is! List) return mine;
      return <String>{...mine.cast<String>(), ...theirs.cast<String>()}
          .toList();
    case MergeRule.encodedRowsById:
      if (mine is! List || theirs is! List) return mine;
      final ids = {for (final row in mine) _idOf(jsonDecode(row as String))};
      return [
        ...mine.cast<String>(),
        for (final row in theirs.cast<String>())
          if (!ids.contains(_idOf(jsonDecode(row)))) row,
      ];
    case MergeRule.rowsById:
      return jsonEncode(
        _mergeRows(jsonDecode(mine as String), jsonDecode(theirs as String)),
      );
    case MergeRule.nestedRowsById:
      final own = jsonDecode(mine as String) as Map<String, Object?>;
      final other = jsonDecode(theirs as String) as Map<String, Object?>;
      final field = entry.rowsField!;
      return jsonEncode({...own, field: _mergeRows(own[field], other[field])});
    case MergeRule.mapEntries:
      return jsonEncode({
        ...jsonDecode(theirs as String) as Map<String, Object?>,
        ...jsonDecode(mine as String) as Map<String, Object?>,
      });
    case MergeRule.periods:
      return _mergePeriods(mine, theirs);
    case MergeRule.days:
      return _mergeDays(mine, theirs);
  }
}

Object? _idOf(Object? row) => row is Map ? row['id'] : null;

List<Object?> _mergeRows(Object? mine, Object? theirs) {
  final own = mine is List ? mine : const [];
  final ids = {for (final row in own) _idOf(row)};
  return [
    ...own,
    if (theirs is List)
      for (final row in theirs)
        if (!ids.contains(_idOf(row))) row,
  ];
}

String _mergePeriods(Object mine, Object theirs) {
  final own = decodePeriods(mine).rows;
  final merged = [...own];
  bool overlaps(CycleEvent a, CycleEvent b) {
    final aEnd = calendarDay(a.endDate ?? a.startDate);
    final bEnd = calendarDay(b.endDate ?? b.startDate);
    return !calendarDay(a.startDate).isAfter(bEnd) &&
        !calendarDay(b.startDate).isAfter(aEnd);
  }

  for (final period in decodePeriods(theirs).rows) {
    final known = own.any((p) => p.id == period.id || overlaps(p, period));
    if (!known) merged.add(period);
  }
  merged.sort((a, b) => b.startDate.compareTo(a.startDate));
  return jsonEncode([for (final period in merged) period.toJson()]);
}

String _mergeDays(Object mine, Object theirs) {
  final own = decodeLogs(mine).rows;
  final days = {for (final log in own) calendarDay(log.date)};
  final merged = [
    ...own,
    for (final log in decodeLogs(theirs).rows)
      if (!days.contains(calendarDay(log.date))) log,
  ]..sort((a, b) => b.date.compareTo(a.date));
  return jsonEncode([for (final log in merged) log.toJson()]);
}
