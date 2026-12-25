import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One versioned JSON object under one preferences key.
///
/// A value written by a newer app version is reported as read-only and never
/// overwritten. A value that cannot be parsed reads as empty.
class JsonRecordStore {
  const JsonRecordStore(this.key, {this.version = 1});

  static const ({Map<String, Object?> data, bool readOnly}) _empty = (
    data: <String, Object?>{},
    readOnly: false,
  );

  final String key;
  final int version;

  Future<({Map<String, Object?> data, bool readOnly})> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return _empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return _empty;
      final data = decoded.map<String, Object?>((k, v) => MapEntry('$k', v));
      final stored = data['version'];
      return (data: data, readOnly: stored is int && stored > version);
    } catch (_) {
      return _empty;
    }
  }

  /// Throws [StateError] when nothing was saved.
  Future<void> write(Map<String, Object?> data) async {
    if ((await read()).readOnly) {
      throw StateError('Saved by a newer version of CycleCare.');
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      key,
      jsonEncode({'version': version, ...data}),
    );
    if (!saved) throw StateError('CycleCare could not save this.');
  }
}

/// Reads a list of rows, skipping any that cannot be read.
List<T> readRows<T>(Object? raw, T? Function(Map<String, Object?> row) read) {
  if (raw is! List) return const [];
  final out = <T>[];
  for (final row in raw) {
    if (row is! Map) continue;
    final value = read(row.map((k, v) => MapEntry('$k', v)));
    if (value != null) out.add(value);
  }
  return out;
}

DateTime? readDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

var _counter = 0;

/// A new row id, unique on this device.
String newRecordId(String prefix) =>
    '${prefix}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '_${(_counter++).toRadixString(36)}';
