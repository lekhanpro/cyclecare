import 'package:flutter/foundation.dart' show immutable;

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'body_places.dart';

/// What the pain is like. Names are stored: added, never renamed.
enum PainKind {
  cramping('Cramping'),
  sharp('Sharp'),
  dull('Dull'),
  burning('Burning'),
  pressure('Pressure');

  const PainKind(this.label);
  final String label;

  String get symbol => 'pain_$name';

  static PainKind? named(Object? name) =>
      values.where((k) => k.name == name).firstOrNull;
}

/// "Mild", "Medium", "Strong" for 1 to 3.
String painStrengthLabel(int strength) => switch (strength) {
  1 => 'Mild',
  2 => 'Medium',
  _ => 'Strong',
};

@immutable
class PainMark {
  const PainMark(this.strength, [this.kinds = const {}])
    : assert(strength >= 1 && strength <= 3);

  final int strength;

  /// Empty means not said.
  final Set<PainKind> kinds;

  /// "Strong, cramping and dull".
  String get label => [
    painStrengthLabel(strength),
    for (final kind in PainKind.values)
      if (kinds.contains(kind)) kind.label.toLowerCase(),
  ].join(', ');

  static PainMark? fromJson(Object? json) {
    if (json is! Map) return null;
    final strength = json['strength'], kinds = json['kinds'];
    if (strength is! int || strength < 1 || strength > 3) return null;
    return PainMark(strength, {
      if (kinds is List)
        for (final name in kinds) ?PainKind.named(name),
    });
  }

  Map<String, Object?> toJson() => {
    'strength': strength,
    if (kinds.isNotEmpty) 'kinds': [for (final kind in kinds) kind.name],
  };

  @override
  bool operator ==(Object other) =>
      other is PainMark &&
      other.strength == strength &&
      other.kinds.length == kinds.length &&
      other.kinds.containsAll(kinds);

  @override
  int get hashCode => Object.hash(strength, Object.hashAllUnordered(kinds));
}

/// Where it hurt on one calendar day, by place.
@immutable
class PainMapDay {
  const PainMapDay(this.day, this.marks, [this.unknown = const {}]);

  final DateTime day;
  final Map<String, PainMark> marks;

  /// Places a newer version wrote. Kept, not shown.
  final Map<String, Object?> unknown;

  static String keyOf(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  /// The id is the day, so merging two copies never makes two of one day.
  Map<String, Object?> toJson() => {
    'id': keyOf(day),
    'marks': {
      for (final entry in marks.entries) entry.key: entry.value.toJson(),
      ...unknown,
    },
  };

  static PainMapDay? fromJson(Map<String, Object?> json) {
    final day = DateTime.tryParse('${json['id']}');
    final raw = json['marks'];
    if (day == null || raw is! Map) return null;
    final marks = <String, PainMark>{}, unknown = <String, Object?>{};
    for (final entry in raw.entries) {
      final mark = PainMark.fromJson(entry.value);
      if (mark != null && BodyPlace.byId('${entry.key}') != null) {
        marks['${entry.key}'] = mark;
      } else {
        unknown['${entry.key}'] = entry.value;
      }
    }
    return PainMapDay(calendarDay(day), marks, unknown);
  }

  /// "Lower belly (strong), lower back (mild)", strongest first.
  String get sentence {
    final sorted = marks.entries.toList()
      ..sort((a, b) => b.value.strength.compareTo(a.value.strength));
    final text = [
      for (final entry in sorted)
        '${BodyPlace.byId(entry.key)!.label.toLowerCase()} '
            '(${painStrengthLabel(entry.value.strength).toLowerCase()})',
    ].join(', ');
    return text.isEmpty ? '' : '${text[0].toUpperCase()}${text.substring(1)}';
  }
}

/// How often each place hurt, over some of the days that have a map.
@immutable
class PainMapSummary {
  const PainMapSummary._(this.days, this.places, this.kinds);

  factory PainMapSummary.of(Iterable<PainMapDay> source) {
    final days = [
      for (final day in source)
        if (day.marks.isNotEmpty) day,
    ];
    final counts = <String, (int, int)>{};
    final kinds = <PainKind, int>{};
    for (final day in days) {
      for (final MapEntry(key: id, value: mark) in day.marks.entries) {
        final (count, sum) = counts[id] ?? (0, 0);
        counts[id] = (count + 1, sum + mark.strength);
      }
      for (final kind in {for (final m in day.marks.values) ...m.kinds}) {
        kinds[kind] = (kinds[kind] ?? 0) + 1;
      }
    }
    final places =
        [
          for (final MapEntry(:key, value: (count, sum)) in counts.entries)
            (place: BodyPlace.byId(key)!, days: count, strength: sum / count),
        ]..sort((a, b) {
          final byDays = b.days.compareTo(a.days);
          return byDays != 0 ? byDays : b.strength.compareTo(a.strength);
        });
    return PainMapSummary._(days.length, places, kinds);
  }

  /// Days with a map. Every count is out of these, never out of all days.
  final int days;

  /// Most days first.
  final List<({BodyPlace place, int days, double strength})> places;
  final Map<PainKind, int> kinds;

  /// How deep to colour each place, 1 to 3, against the place that hurt most.
  Map<String, int> get levels {
    if (places.isEmpty) return const {};
    final most = places.first.days;
    return {
      for (final entry in places)
        entry.place.id: (entry.days * 3 / most).ceil().clamp(1, 3),
    };
  }
}

/// The days of [days] that fall in each phase, by [phaseOf]. Days it cannot
/// place are left out.
Map<CyclePhase, List<PainMapDay>> painByPhase(
  Iterable<PainMapDay> days,
  CyclePhase? Function(DateTime day) phaseOf,
) {
  final out = <CyclePhase, List<PainMapDay>>{};
  for (final day in days) {
    if (day.marks.isEmpty) continue;
    if (phaseOf(day.day) case final phase?) (out[phase] ??= []).add(day);
  }
  return out;
}

/// The same by month, newest first, as the first day of the month.
Map<DateTime, List<PainMapDay>> painByMonth(Iterable<PainMapDay> days) {
  final out = <DateTime, List<PainMapDay>>{};
  final sorted = [
    for (final day in days)
      if (day.marks.isNotEmpty) day,
  ]..sort((a, b) => b.day.compareTo(a.day));
  for (final day in sorted) {
    (out[DateTime(day.day.year, day.day.month)] ??= []).add(day);
  }
  return out;
}
