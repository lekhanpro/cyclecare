import 'package:flutter/widgets.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/units.dart';
import '../domain/cycle_models.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import '../domain/tracking_options.dart';
import 'log_fields.dart';
import 'log_tiles.dart';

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
    required this.label,
    this.symbol,
    this.icon = AppIcons.tag,
  });

  /// Catalogue group id, or empty for the stand-in for private entries.
  final String group;
  final AppTone tone;

  /// The picture of the thing itself, by `AppSymbol` name.
  final String? symbol;

  /// In its place where there is none: a person's own tag.
  final IconData icon;
  final String label;

  DayEntry named(String label) =>
      DayEntry(group: group, tone: tone, symbol: symbol, label: label);

  /// Says that something is there, and nothing about what.
  static const private = DayEntry(
    group: '',
    tone: AppTone.neutral,
    icon: AppIcons.locked,
    label: 'Private entry',
  );
}

AppTone _toneOf(LogGroup group, LogField field) =>
    field.id == 'energy' ? AppTone.honey : logGroupTone(group.id);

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
  void add(LogGroup group, LogField field, String? symbol, String label) =>
      entries.add(
        DayEntry(
          group: group.id,
          tone: _toneOf(group, field),
          symbol: symbol,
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
      if (field.id == 'flow') {
        final flow = value as FlowIntensity;
        add(group, field, _symbolOf(field, flow), switch (flow) {
          FlowIntensity.none => 'No bleeding',
          FlowIntensity.spotting => flow.label,
          _ => '${flow.label} flow',
        });
      } else if (field.id == 'medicineName') {
        add(
          group,
          field,
          logFieldSymbol(field),
          [value, ?log.medicineDose].join(', '),
        );
      } else if (value is List) {
        for (final item in value.cast<String>()) {
          add(
            group,
            field,
            _symbolOf(field, item),
            canonicalOption(field.jsonKey, item),
          );
        }
      } else if (field.kind == LogFieldKind.text) {
        add(group, field, logFieldSymbol(field), '$value');
      } else {
        final label =
            _amount(field, value, units) ??
            logFieldSummary(field, log, units: units)!;
        add(
          group,
          field,
          _symbolOf(field, value),
          // A bare "None" does not say of what.
          label == 'None' ? '${logFieldLabel(field)}: none' : label,
        );
      }
    }
    if (group.id == 'flow') {
      for (final detail in _bleeding(log)) {
        add(group, group.fields.first, 'bleeding', detail);
      }
    }
    if (group.id == 'pain') {
      for (final detail in log.painContexts) {
        if (hidePrivate) {
          private = true;
        } else {
          add(group, group.fields.first, 'pain_diary', detail);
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

String? _symbolOf(LogField field, Object value) {
  final known = value is String ? canonicalOption(field.jsonKey, value) : value;
  for (final option in field.options) {
    if (option.value == known || option.label == known) {
      return logOptionSymbol(field, option);
    }
  }
  // A person's own words, or a word from an older version.
  return field.options.isEmpty ? logFieldSymbol(field) : null;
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

/// What the list shows of [log]. [filter] leaves the other groups out; under
/// Notes, a private day still says that something is there.
List<DayEntry> listedEntries(
  DailyLog log, {
  required DayFilter filter,
  Units units = const Units(),
  bool hidePrivate = false,
}) => [
  for (final entry in dayEntries(log, units: units, hidePrivate: hidePrivate))
    if (entry.group.isEmpty
        ? filter == DayFilter.all || filter == DayFilter.notes
        // The usual way of taking a temperature is not news.
        : entry.label != 'Usual conditions' &&
              (filter.groups.isEmpty || filter.groups.contains(entry.group)))
      entry,
];
