import '../../../core/utils/calendar_day.dart';
import '../../../core/utils/units.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/tracking_options.dart';

/// The part of a daily log the companion may know about.
///
/// The garden, the notes, the small things and the moments are all worked out
/// from this and nothing else. Intimacy, protection, libido, tests, medicine,
/// weight and written notes are not here, so no later rule can let one of them
/// show. A day with only such a record is the same as a day with none.
class CompanionRecord {
  const CompanionRecord({
    required this.date,
    this.flow,
    this.pain,
    this.symptoms = const [],
    this.moods = const [],
    this.energy,
    this.sleepHours,
    this.exercised = false,
    this.careActions = const [],
    this.waterMl,
  });

  final DateTime date;
  final FlowIntensity? flow;
  final int? pain;
  final List<String> symptoms;
  final List<String> moods;
  final String? energy;
  final double? sleepHours;
  final bool exercised;
  final List<String> careActions;
  final int? waterMl;

  bool get bled => flow != null && flow != FlowIntensity.none;
  bool get highPain => (pain ?? 0) >= 7;

  /// Null when the log holds nothing but private fields. Other things that are
  /// not named here, such as a tag someone wrote, still make it a recorded day.
  static CompanionRecord? from(DailyLog? log) {
    if (log == null || !_hasOpen(log)) return null;
    return CompanionRecord(
      date: calendarDay(log.date),
      flow: log.flow,
      pain: log.painLevel,
      symptoms: [
        for (final s in log.symptoms)
          if (_symptoms.contains(canonicalOption('symptoms', s)))
            canonicalOption('symptoms', s),
      ],
      moods: [
        for (final m in log.moods)
          if (_moods.contains(canonicalOption('mood', m)))
            canonicalOption('mood', m),
      ],
      energy: log.energy,
      sleepHours: log.sleepHours,
      exercised: log.exerciseTypes.isNotEmpty || (log.exerciseMinutes ?? 0) > 0,
      careActions: log.careActions,
      waterMl: log.waterMl,
    );
  }

  /// Whether a log holds anything that is not private.
  static bool _hasOpen(DailyLog log) => log
      .copyWith(
        intimacy: null,
        protection: null,
        libido: null,
        pregnancyTest: null,
        ovulationTest: null,
        testNote: null,
        medicineTaken: null,
        medicineName: null,
        medicineDose: null,
        weightKg: null,
        heightCm: null,
        notes: '',
      )
      .hasObservations;

  /// Changes when anything the companion can see changes.
  String get signature => [
    flow?.name,
    pain,
    symptoms,
    moods,
    energy,
    sleepHours,
    exercised,
    careActions,
    waterMl,
  ].join('|');

  /// What the day holds, in a few words, for the garden list and for speech.
  String get summary => describe();

  /// [summary], with water in the person's own unit.
  String describe({VolumeUnit volume = VolumeUnit.millilitres}) {
    final parts = <String>[
      if (bled) '${flow!.label} flow',
      if (moods.isNotEmpty) moods.take(3).join(', ').toLowerCase(),
      if (energy != null) 'energy ${energy!.toLowerCase()}',
      if (symptoms.isNotEmpty) symptoms.take(3).join(', ').toLowerCase(),
      if (pain != null) 'pain $pain of 10',
      if (sleepHours != null) '${_hours(sleepHours!)} hours of sleep',
      if (exercised) 'movement',
      if (careActions.isNotEmpty) 'care noted',
      if (waterMl != null) '${volume.show(waterMl!)} of water',
    ];
    if (parts.isEmpty) return 'A day you recorded';
    final text = parts.take(4).join(', ');
    return text[0].toUpperCase() + text.substring(1);
  }

  static String _hours(double h) =>
      h == h.roundToDouble() ? '${h.round()}' : h.toStringAsFixed(1);

  /// Built-in symptoms only: a tag someone wrote can say anything. Left out as
  /// well are those about weight, food, fertility and intimate health.
  static final Set<String> _symptoms = catalogueSymptomOptions.toSet()
    ..removeAll(const {
      'Weight gain',
      'Cravings',
      'Hunger',
      'Appetite changes',
      'Ovulation pain',
      'Bleeding',
      'Spotting',
      'Vaginal dryness',
      'Vaginal irritation',
      'Breast texture changes',
    });

  static final Set<String> _moods = catalogueMoodOptions.toSet()
    ..removeAll(const {'Sexy', 'Horny', 'In love'});
}
