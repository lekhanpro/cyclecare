import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/log_edit.dart';
import '../../tracking/domain/log_symbols.g.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../../tracking/domain/tracking_options.dart';

/// How many choices the widget is given. It shows as many as fit.
const int quickLogLimit = 12;

/// Offered on a home screen until somebody has favourites, and after them.
const List<String> _usual = [
  'mood|Calm',
  'mood|Happy',
  'mood|Tired',
  'mood|Irritable',
  'symptomsBody|Cramps',
  'symptomsBody|Headache',
  'symptomsDigestion|Bloating',
  'symptomsRest|Fatigue',
  'mood|Sad',
  'mood|Anxious',
  'symptomsBody|Back pain',
  'symptomsDigestion|Nausea',
];

/// Never on a home screen, where somebody beside the person can read it.
const Set<String> _notInSight = {
  'mood|Horny',
  'mood|Sexy',
  'symptomsBody|Bleeding',
  'symptomsBody|Vaginal dryness',
  'symptomsBody|Vaginal irritation',
  'symptomsBody|Ovulation pain',
  'symptomsSkin|Spotting',
};

String? quickLogSymbol(LogPick pick) => logSymbols[pick.id];

/// The moods and symptoms on the quick log: the person's favourites first, then
/// the usual ones.
List<LogPick> quickLogPicks(List<LogPick> favourites) {
  bool fits(LogPick pick) =>
      (pick.field.id == 'mood' || pick.field.id.startsWith('symptoms')) &&
      !privateLogGroups.contains(logGroupOf(pick.field.id)?.id) &&
      quickLogSymbol(pick) != null &&
      !_notInSight.contains(pick.id);
  return {
    for (final pick in favourites)
      if (fits(pick)) pick,
    for (final id in _usual) ?LogPick.tryParse(id),
  }.take(quickLogLimit).toList();
}

/// Whether [log] already has [pick], under any name it was stored by.
bool hasPick(DailyLog? log, LogPick pick) {
  if (log == null) return false;
  final stored = pick.field.binding.read(log);
  final key = pick.field.jsonKey;
  final wanted = canonicalOption(key, pick.option.label);
  return switch (stored) {
    final List<Object?> items => items.any(
      (item) => item is String && canonicalOption(key, item) == wanted,
    ),
    final String item => canonicalOption(key, item) == wanted,
    _ => false,
  };
}

/// Adds [pick] to [log] and leaves everything else as it was.
DailyLog addPick(DailyLog log, LogPick pick) => LogEdit.toggle(
  pick.field,
  pick.option.label,
  on: true,
).apply(log);
