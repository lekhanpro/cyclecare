import 'dart:convert';

import 'cycle_models.dart';

/// Applies what changed between [base] and [edited] to [latest].
///
/// A form holds a copy of the day while it is open. Another screen can record
/// something in the meantime (water from Home, for example), so saving the
/// whole copy would erase it. Only fields the person touched are written; in
/// a list, only the items they added or removed.
DailyLog mergeLogEdits({
  required DailyLog base,
  required DailyLog edited,
  required DailyLog latest,
}) {
  final from = base.toJson();
  final to = edited.toJson();
  final result = {...latest.toJson()};
  final keys = {...from.keys, ...to.keys}
    ..removeAll(const ['date', 'schema', 'mood']);
  for (final key in keys) {
    final before = from[key];
    final after = to[key];
    if (jsonEncode(before) == jsonEncode(after)) continue;
    final current = result[key];
    if (before is List && after is List && current is List) {
      result[key] = [
        for (final item in current)
          if (after.contains(item) || !before.contains(item)) item,
        for (final item in after)
          if (!before.contains(item) && !current.contains(item)) item,
      ];
    } else if (before is Map && after is Map && current is Map) {
      result[key] = {
        for (final MapEntry(key: name, :value) in current.entries)
          if (after.containsKey(name) || !before.containsKey(name)) name: value,
        for (final MapEntry(key: name, :value) in after.entries)
          if (before[name] != value) name: value,
      };
    } else {
      result[key] = after;
    }
  }
  // `mood` repeats the first of `moods` for older app versions.
  final moods = result['moods'];
  if (moods is List) result['mood'] = moods.isEmpty ? null : moods.first;
  return DailyLog.fromJson(result);
}
