import 'cycle_models.dart';
import 'logging_catalog.dart';
import 'tracking_options.dart';

bool logValuesEqual(Object? a, Object? b) {
  if (a is List && b is List) {
    return a.length == b.length &&
        [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);
  }
  return a == b;
}

/// One change to one field, replayable over whatever is stored by the time it
/// is saved. That is what keeps the Log from overwriting water added on Home
/// or a mood from the companion: it never carries a copy of the day.
class LogEdit {
  /// Records [value], or clears the field when it is null.
  const LogEdit.set(this.field, this.value)
    : item = null,
      on = true,
      _ofLevel = false,
      expected = _any;

  /// Adds [item] to a multi-select field, or takes it out.
  const LogEdit.toggle(this.field, String this.item, {required this.on})
    : value = null,
      _ofLevel = false,
      expected = _any;

  /// Says how strong the recorded symptom [item] was, 1 to 3, or takes that
  /// back when [level] is null. Does nothing on a day without the symptom.
  const LogEdit.level(this.field, String this.item, int? level)
    : value = level,
      on = true,
      _ofLevel = true,
      expected = _any;

  const LogEdit._restore(this.field, this.value, this.expected)
    : item = null,
      _ofLevel = false,
      on = true;

  static const Object _any = Object();

  final LogField field;
  final Object? value;
  final String? item;
  final bool on;

  /// About a symptom's strength, not about whether it was there.
  final bool _ofLevel;

  /// An undo only applies while the field still holds what it is undoing.
  final Object? expected;

  bool get isUndo => !identical(expected, _any);

  /// Two edits with the same key are one edit still being made.
  String get key => item == null
      ? field.id
      : _ofLevel
      ? '${field.id}|$item|level'
      : '${field.id}|$item';

  bool _is(Object? stored) =>
      stored is String &&
      canonicalOption(field.jsonKey, stored) ==
          canonicalOption(field.jsonKey, item!);

  List<String> _items(DailyLog log) => [
    ...?(field.binding.read(log) as List?)?.cast<String>(),
  ];

  DailyLog apply(DailyLog log) {
    if (item == null) {
      if (isUndo && !logValuesEqual(field.binding.read(log), expected)) {
        return log;
      }
      return value == null
          ? field.binding.clear(log)
          : field.binding.write(log, value);
    }
    if (_ofLevel) {
      final levels = {...log.symptomLevels};
      for (final stored in _items(log)) {
        if (!_is(stored)) continue;
        if (value case final int level) {
          levels[stored] = level;
        } else {
          levels.remove(stored);
        }
      }
      return log.copyWith(symptomLevels: levels);
    }
    final items = _items(log);
    if (on == items.any(_is)) return log;
    return field.binding.write(log, [
      for (final stored in items)
        if (on || !_is(stored)) stored,
      if (on) item!,
    ]);
  }

  /// What takes this edit back, given the day [before] it.
  List<LogEdit> inverse(DailyLog before) {
    if (item == null) {
      return [LogEdit._restore(field, field.binding.read(before), value)];
    }
    if (_ofLevel) {
      return [
        for (final stored in _items(before))
          if (_is(stored) && before.symptomLevels[stored] != value)
            LogEdit.level(field, stored, before.symptomLevels[stored]),
      ];
    }
    if (on) {
      return [
        if (!_items(before).any(_is)) LogEdit.toggle(field, item!, on: false),
      ];
    }
    return [
      // As stored, which may be an older name for the same thing.
      for (final stored in _items(before))
        if (_is(stored)) ...[
          LogEdit.toggle(field, stored, on: true),
          if (before.symptomLevels[stored] case final level?)
            LogEdit.level(field, stored, level),
        ],
    ];
  }

  /// The same undo, aimed at a later value of the same field.
  LogEdit retarget(Object? value) =>
      item == null ? LogEdit._restore(field, this.value, value) : this;
}
