import '../../tracking/domain/cycle_models.dart';

/// The moods the check-in asks about. The log has the rest.
const List<String> checkInMoods = [
  'Happy',
  'Calm',
  'Sad',
  'Energetic',
  'Sensitive',
  'Anxious',
  'Irritable',
];

/// The four symptoms the check-in asks about.
const List<String> checkInSymptoms = [
  'Cramps',
  'Headache',
  'Bloating',
  'Fatigue',
];

/// What one check-in says. Everything else about the day is left alone.
class CheckIn {
  const CheckIn({this.moods = const {}, this.energy, this.symptoms = const {}});

  /// Today's log as the check-in shows it. [offered] are the moods on screen;
  /// others stay in the log without being shown.
  factory CheckIn.of(DailyLog? log, {required List<String> offered}) => CheckIn(
    moods: {...?log?.moods.where(offered.contains)},
    energy: log?.energy,
    symptoms: {...?log?.symptoms.where(checkInSymptoms.contains)},
  );

  final Set<String> moods;
  final String? energy;
  final Set<String> symptoms;

  CheckIn copyWith({
    Set<String>? moods,
    Object? energy = _keep,
    Set<String>? symptoms,
  }) => CheckIn(
    moods: moods ?? this.moods,
    energy: identical(energy, _keep) ? this.energy : energy as String?,
    symptoms: symptoms ?? this.symptoms,
  );

  static const Object _keep = Object();

  bool sameAs(CheckIn other) =>
      energy == other.energy &&
      _equal(moods, other.moods) &&
      _equal(symptoms, other.symptoms);

  static bool _equal(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);

  /// Writes what changed since [before] over [latest], the log as it is stored
  /// now. Fields and choices that were not touched, or not on screen, stay.
  DailyLog applyTo(DailyLog latest, {required CheckIn before}) {
    List<String> merge(List<String> stored, Set<String> was, Set<String> now) {
      if (_equal(was, now)) return stored;
      return [
        for (final item in stored)
          if (now.contains(item) || !was.contains(item)) item,
        for (final item in now)
          if (!was.contains(item) && !stored.contains(item)) item,
      ];
    }

    final nextMoods = merge(latest.moods, before.moods, moods);
    return latest.copyWith(
      moods: nextMoods.length > DailyLog.maxMoods
          ? nextMoods.sublist(nextMoods.length - DailyLog.maxMoods)
          : nextMoods,
      energy: energy == before.energy ? latest.energy : energy,
      symptoms: merge(latest.symptoms, before.symptoms, symptoms),
    );
  }
}
