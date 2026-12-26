import 'package:flutter/widgets.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/units.dart';
import '../domain/cycle_models.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import '../domain/tracking_options.dart';
import 'log_fields.dart';

// ─────────────────────────────────────────────────────────────────────────────
// A recorded day in words and colours
//
// The day under the calendar, the list of days and their filters all read a
// record through here, so a thing has one name, one picture and one colour, and
// what is private is held back in one place.
// ─────────────────────────────────────────────────────────────────────────────

/// One thing recorded on a day.
class DayEntry {
  const DayEntry({
    required this.group,
    required this.tone,
    required this.icon,
    required this.label,
  });

  /// Catalogue group id, or empty for the stand-in for private entries.
  final String group;
  final AppTone tone;
  final IconData icon;
  final String label;

  /// Says that something is there, and nothing about what.
  static const private = DayEntry(
    group: '',
    tone: AppTone.neutral,
    icon: AppIcons.locked,
    label: 'Private entry',
  );
}

const _toneOfGroup = {
  'flow': AppTone.rose,
  'mood': AppTone.peach,
  'symptoms': AppTone.violet,
  'pain': AppTone.clay,
  'fertility': AppTone.teal,
  'body': AppTone.blue,
  'rest': AppTone.blue,
  'movement': AppTone.honey,
  'intimacy': AppTone.magenta,
  'tests': AppTone.teal,
  'medication': AppTone.sage,
};

AppTone _toneOf(LogGroup group, LogField field) => field.id == 'energy'
    ? AppTone.honey
    : _toneOfGroup[group.id] ?? AppTone.neutral;

/// Everything recorded in [log], one entry for each thing, except the person's
/// own words, which are in [dayNote].
///
/// With [hidePrivate], everything in a private section becomes a single
/// "Private entry".
List<DayEntry> dayEntries(
  DailyLog log, {
  Units units = const Units(),
  bool hidePrivate = false,
}) {
  final entries = <DayEntry>[];
  var private = false;
  void add(LogGroup group, LogField field, IconData icon, String label) =>
      entries.add(
        DayEntry(
          group: group.id,
          tone: _toneOf(group, field),
          icon: icon,
          label: label,
        ),
      );

  for (final group in LoggingCatalog.groups) {
    final hidden = hidePrivate && privateLogGroups.contains(group.id);
    for (final field in group.fields) {
      final value = field.binding.read(log);
      if (value == null) continue;
      if (hidden) {
        private = true;
        continue;
      }
      if (field.id == 'notes' || field.id == 'medicineDose') continue;
      final icon = AppIcons.named(field.icon);
      if (field.id == 'flow') {
        final flow = value as FlowIntensity;
        add(group, field, _iconOf(field, flow, icon), switch (flow) {
          FlowIntensity.none => 'No bleeding',
          FlowIntensity.spotting => flow.label,
          _ => '${flow.label} flow',
        });
      } else if (field.id == 'medicineName') {
        add(group, field, icon, [value, ?log.medicineDose].join(', '));
      } else if (value is List) {
        for (final item in value) {
          add(
            group,
            field,
            _iconOf(field, item, icon),
            canonicalOption(field.jsonKey, '$item'),
          );
        }
      } else if (field.kind == LogFieldKind.text) {
        add(group, field, icon, '$value');
      } else {
        final label =
            _amount(field, value, units) ??
            logFieldSummary(field, log, units: units)!;
        add(
          group,
          field,
          _iconOf(field, value, icon),
          // A bare "None" does not say of what.
          label == 'None' ? '${logFieldLabel(field)}: none' : label,
        );
      }
    }
    if (group.id == 'flow') {
      for (final detail in _bleeding(log)) {
        add(group, group.fields.first, AppIcons.period, detail);
      }
    }
    if (group.id == 'pain') {
      for (final detail in log.painContexts) {
        if (hidePrivate) {
          private = true;
        } else {
          add(group, group.fields.first, AppIcons.pain, detail);
        }
      }
    }
  }
  return [...entries, if (private) DayEntry.private];
}

/// Numbers people know by their unit do without the name of the field.
String? _amount(LogField field, Object value, Units units) {
  if (field.kind != LogFieldKind.number) return null;
  final amount = LogNumberSpec(field, units).withUnit(value as num);
  return switch (field.id) {
    'sleepHours' => '$amount sleep',
    'waterMl' => '$amount water',
    _ => amount,
  };
}

IconData _iconOf(LogField field, Object? value, IconData fallback) {
  final known = value is String ? canonicalOption(field.jsonKey, value) : value;
  for (final option in field.options) {
    if (option.value == known || option.label == known) {
      return AppIcons.named(option.icon);
    }
  }
  return fallback;
}

/// The optional detail about bleeding, which is not in the catalogue.
List<String> _bleeding(DailyLog log) {
  String count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
  return [
    if (log.padCount case final n?) count(n, 'pad'),
    if (log.tamponCount case final n?) count(n, 'tampon'),
    if (log.cupEmpties case final n?) 'Cup emptied $n×',
    if (log.cupMl case final ml?) 'Cup: $ml ml',
    if (log.changeRate case final rate?) 'Changed ${_lower(rate)}',
    if (log.nightChanges case final n?) '${count(n, 'change')} overnight',
    if (log.largeClots case final yes?) yes ? 'Large clots' : 'No large clots',
    if (log.leaks case final yes?)
      yes ? 'Bled through' : 'Did not bleed through',
    if (log.bleedingMissed == true) 'Bleeding got in the way',
  ];
}

String _lower(String text) => '${text[0].toLowerCase()}${text.substring(1)}';

/// The person's own words for a day, or null.
String? dayNote(DailyLog? log, {bool hidePrivate = false}) {
  final note = log?.notes.trim() ?? '';
  return hidePrivate || note.isEmpty ? null : note;
}

/// What the list of days can be narrowed to.
enum DayFilter {
  all('All', {}),
  period('Period', {'flow'}),
  symptoms('Symptoms', {'symptoms', 'pain'}),
  mood('Mood', {'mood'}),
  notes('Notes', {'personal'});

  const DayFilter(this.label, this.groups);
  final String label;

  /// Catalogue groups it keeps. Empty keeps everything.
  final Set<String> groups;

  /// Whether [log] holds something this filter shows. Asked for every day on
  /// record, so it reads fields instead of building entries.
  bool keeps(DailyLog log) => switch (this) {
    all => log.hasObservations,
    period => log.flow != null && log.flow != FlowIntensity.none,
    symptoms =>
      log.painLevel != null ||
          log.painLocations.isNotEmpty ||
          _symptomFields.any((field) => field.isLogged(log)),
    mood => log.moods.isNotEmpty,
    notes => log.notes.trim().isNotEmpty || _tags.isLogged(log),
  };

  static final _symptomFields = [
    for (final field
        in LoggingCatalog.groups.firstWhere((g) => g.id == 'symptoms').fields)
      field.binding,
  ];
  static final _tags = LoggingCatalog.field('customTags')!.binding;
}

/// A line of the list: things of one colour, in words.
typedef DayLine = ({AppTone tone, String text});

/// [log] as a few lines for the list. [filter] leaves the other groups out;
/// under Notes, a private day still says that something is there.
List<DayLine> dayLines(
  DailyLog log, {
  required DayFilter filter,
  Units units = const Units(),
  bool hidePrivate = false,
}) {
  final byTone = <AppTone, List<String>>{};
  var private = false;
  for (final entry in dayEntries(log, units: units, hidePrivate: hidePrivate)) {
    if (entry.group.isEmpty) {
      private = filter == DayFilter.all || filter == DayFilter.notes;
    } else if (filter.groups.isEmpty || filter.groups.contains(entry.group)) {
      // The usual way of taking a temperature is not news.
      if (entry.label == 'Usual conditions') continue;
      (byTone[entry.tone] ??= []).add(entry.label);
    }
  }
  final note = dayNote(log, hidePrivate: hidePrivate);
  return [
    for (final MapEntry(:key, :value) in byTone.entries)
      (tone: key, text: value.join(', ')),
    if (note != null && (filter == DayFilter.all || filter == DayFilter.notes))
      (tone: AppTone.neutral, text: '“$note”'),
    if (private) (tone: AppTone.neutral, text: DayEntry.private.label),
  ];
}
