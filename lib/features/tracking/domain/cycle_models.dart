import 'ovulation_signals.dart';
import '../../../core/utils/date_helpers.dart';
import 'day_probabilities.dart';

/// Identifies the JSON envelope written by CycleCare backups.
///
/// Exports without these fields predate the envelope and remain readable as
/// legacy backups. Once an envelope is present, readers must understand its
/// exact version before interpreting any health records inside it.
class CycleBackupFormat {
  CycleBackupFormat._();

  static const String identifier = 'cyclecare-backup';
  static const int currentVersion = 1;
}

/// The word for a symptom strength in [DailyLog.symptomLevels].
String symptomLevelLabel(int level) => switch (level) {
  1 => 'Light',
  2 => 'Medium',
  _ => 'Strong',
};

/// "Cramps (strong)", or the name alone when no strength was given.
String symptomWithLevel(String symptom, int? level) => level == null
    ? symptom
    : '$symptom (${symptomLevelLabel(level).toLowerCase()})';

/// Menstrual flow. Persisted by [name], so new values must only ever be
/// appended — never reordered or renamed — to keep [intensity] stable.
enum FlowIntensity {
  none,
  spotting,
  light,
  medium,
  heavy,

  /// Added in DailyLog schema 2.
  veryHeavy;

  String get label => switch (this) {
        FlowIntensity.none => 'None',
        FlowIntensity.spotting => 'Spotting',
        FlowIntensity.light => 'Light',
        FlowIntensity.medium => 'Medium',
        FlowIntensity.heavy => 'Heavy',
        FlowIntensity.veryHeavy => 'Very heavy',
      };

  /// 0–5 weight (none = 0 … very heavy = 5), for charting and averaging.
  int get intensity => index;
}

enum DayStatus {
  /// Bleeding recorded as part of a period.
  period,

  /// Spotting logged outside a period. Recorded, but not a period day.
  spotting,

  /// Estimated, never recorded: the next period, or the days still expected
  /// in the one in progress.
  predictedPeriod,

  /// The six days most likely to be fertile.
  fertile,

  /// The rest of the wider window: less likely, still possible.
  fertilePossible,
  ovulation,
  pms,
  normal,
}

/// The four phases of a menstrual cycle.
///
/// Defined in the domain rather than the theme so the prediction engine can
/// return a type instead of a bare string, and so presentation code stops
/// comparing `phase == 'Luteal'` — a comparison that silently breaks the
/// moment a label is reworded or localised.
enum CyclePhase {
  menstrual,
  follicular,
  ovulation,
  luteal;

  String get label => switch (this) {
        CyclePhase.menstrual => 'Menstrual',
        CyclePhase.follicular => 'Follicular',
        CyclePhase.ovulation => 'Ovulation',
        CyclePhase.luteal => 'Luteal',
      };

  /// Short, non-clinical summary shown beneath the phase name.
  String get summary => switch (this) {
        CyclePhase.menstrual => 'Bleeding days. Some people feel tired or crampy, others do not.',
        CyclePhase.follicular => 'The days after a period. Its length varies the most.',
        CyclePhase.ovulation => 'Estimated fertile days. This is an estimate.',
        CyclePhase.luteal => 'The days before a period. Some people notice PMS.',
      };

  static CyclePhase fromLabel(String? value) => switch (value?.toLowerCase()) {
        'menstrual' => CyclePhase.menstrual,
        'follicular' => CyclePhase.follicular,
        'ovulation' => CyclePhase.ovulation,
        'luteal' => CyclePhase.luteal,
        _ => CyclePhase.follicular,
      };
}

/// The phase of one cycle day. Every screen, chart and shared summary asks
/// here, so they cannot disagree.
///
/// [ovulationDay] is the estimated day, 1-based. It is one day on purpose: the
/// uncertainty around it is the fertile window, not a longer phase.
CyclePhase cyclePhaseOnDay({
  required int cycleDay,
  required int periodLength,
  required int ovulationDay,
}) {
  if (cycleDay <= periodLength) return CyclePhase.menstrual;
  if (cycleDay < ovulationDay) return CyclePhase.follicular;
  if (cycleDay == ovulationDay) return CyclePhase.ovulation;
  return CyclePhase.luteal;
}

enum TrackingGoal {
  trackPeriods,
  tryingToConceive,
  pregnancy,
  perimenopause,
  symptomWellness;

  String get label {
    return switch (this) {
      TrackingGoal.trackPeriods => 'Track periods',
      TrackingGoal.tryingToConceive => 'Trying to conceive',
      TrackingGoal.pregnancy => 'Pregnancy',
      TrackingGoal.perimenopause => 'Perimenopause',
      TrackingGoal.symptomWellness => 'Symptom wellness',
    };
  }
}

class CycleEvent {
  const CycleEvent({
    required this.id,
    required this.startDate,
    this.endDate,
    this.flow = FlowIntensity.medium,
    this.symptoms = const [],
    this.notes = '',
    this.excludeFromPredictions = false,
    this.predictionExclusionReason,
    this.confirmedThrough,
    this.lengthConfirmed = false,
  });

  final String id;
  final DateTime startDate;

  /// The last day of bleeding, once the person said it ended. Null means the
  /// end is unknown, never that the period lasted one day.
  final DateTime? endDate;
  final FlowIntensity flow;
  final List<String> symptoms;
  final String notes;
  /// Excludes the cycle beginning here, retaining this start as a boundary.
  final bool excludeFromPredictions;
  final String? predictionExclusionReason;

  /// While the end is unknown: the latest day bleeding was recorded, when
  /// that is later than [startDate].
  final DateTime? confirmedThrough;

  /// The person said the cycle beginning here really was that long, so a long
  /// gap is not read as a period that went unlogged.
  final bool lengthConfirmed;

  /// The last day known to belong to this period. Not an end date: see
  /// [endDate].
  DateTime get lastRecordedDay {
    final start = calendarDay(startDate);
    final last = calendarDay(endDate ?? confirmedThrough ?? startDate);
    return last.isBefore(start) ? start : last;
  }

  bool covers(DateTime date) {
    final day = calendarDay(date);
    return !day.isBefore(calendarDay(startDate)) &&
        !day.isAfter(lastRecordedDay);
  }

  /// Pass null for [endDate] or [confirmedThrough] to clear it.
  CycleEvent copyWith({
    String? id,
    DateTime? startDate,
    Object? endDate = _keep,
    FlowIntensity? flow,
    List<String>? symptoms,
    String? notes,
    bool? excludeFromPredictions,
    Object? predictionExclusionReason = _keep,
    Object? confirmedThrough = _keep,
    bool? lengthConfirmed,
  }) {
    return CycleEvent(
      id: id ?? this.id,
      startDate: startDate ?? this.startDate,
      endDate: _pick<DateTime>(endDate, this.endDate),
      flow: flow ?? this.flow,
      symptoms: symptoms ?? this.symptoms,
      notes: notes ?? this.notes,
      excludeFromPredictions:
          excludeFromPredictions ?? this.excludeFromPredictions,
      predictionExclusionReason:
          _pick<String>(predictionExclusionReason, this.predictionExclusionReason),
      confirmedThrough: _pick<DateTime>(confirmedThrough, this.confirmedThrough),
      lengthConfirmed: lengthConfirmed ?? this.lengthConfirmed,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'flow': flow.name,
      'symptoms': symptoms,
      'notes': notes,
      'excludeFromPredictions': excludeFromPredictions,
      'predictionExclusionReason': predictionExclusionReason,
      // Added in 3.0 and written only when set, so older exports are unchanged.
      if (confirmedThrough != null)
        'confirmedThrough': confirmedThrough!.toIso8601String(),
      if (lengthConfirmed) 'lengthConfirmed': true,
    };
  }

  factory CycleEvent.fromJson(Map<String, Object?> json) {
    return CycleEvent(
      id: json['id'] as String,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: json['endDate'] == null
          ? null
          : DateTime.parse(json['endDate'] as String),
      flow: FlowIntensity.values.byName(json['flow'] as String? ?? 'medium'),
      symptoms: (json['symptoms'] as List<dynamic>? ?? const []).cast<String>(),
      notes: json['notes'] as String? ?? '',
      excludeFromPredictions: json['excludeFromPredictions'] as bool? ?? false,
      predictionExclusionReason: json['predictionExclusionReason'] as String?,
      confirmedThrough: json['confirmedThrough'] == null
          ? null
          : DateTime.parse(json['confirmedThrough'] as String),
      lengthConfirmed: json['lengthConfirmed'] as bool? ?? false,
    );
  }
}

/// Marks a [DailyLog.copyWith] argument that was not passed, so that passing
/// an explicit `null` can clear a nullable field.
const Object _keep = _Keep();

class _Keep {
  const _Keep();
}

T? _pick<T>(Object? value, T? current) =>
    identical(value, _keep) ? current : value as T?;

/// One day's observations.
///
/// ## Observation states (schema 2)
///
/// Every observation is optional, and the model keeps four states apart:
///
/// * **not logged**: `null`, an empty list, or empty [notes]. Never a finding.
/// * **explicit none or zero**: e.g. `painLevel == 0` (no pain),
///   `waterMl == 0` (drank nothing), `flow == FlowIntensity.none`,
///   `medicineTaken == false` (not taken), the 'None' option of a choice.
/// * **unknown**: an uncertain answer stored as its option label, e.g.
///   'Not sure', 'Unclear', 'Not taken' (test), 'Prefer not to say'.
/// * **a selected value**.
///
/// Missing data is never converted to zero, a negative result or none.
///
/// ## JSON
///
/// Keys are the logging catalogue field ids. Two multi-select fields have
/// plural Dart names: `painLocation` -> [painLocations] and
/// `exerciseType` -> [exerciseTypes]. The catalogue's four symptom fields and
/// custom tags all share the `symptoms` key. `symptomLevels` is an optional map
/// from a symptom to its strength, added in 3.1; older versions ignore it.
/// Records carry `'schema': 2`; a
/// record without `schema` (or with `schema: 1`) is a legacy record and is
/// migrated on read, see [DailyLog.fromJson].
///
/// The catalogue `mood` field is multi-select and is written under two keys:
/// `moods` (every mood, in the order chosen) and `mood` (the first of them),
/// so an older app version that only knows `mood` still reads the primary
/// mood. See [moods].
class DailyLog {
  /// [mood] and [moods] describe the same observation. Pass either one:
  /// `mood: 'Calm'` is the same as `moods: ['Calm']`. When both are given,
  /// nothing is dropped: [mood] comes first, followed by the other [moods].
  const DailyLog({
    required this.date,
    this.flow,
    String? mood,
    List<String> moods = const [],
    this.symptoms = const [],
    this.painLevel,
    this.painLocations = const [],
    this.painInterference,
    Map<String, int> symptomLevels = const {},
    this.discharge,
    this.cervicalMucus,
    this.cervicalPosition,
    this.cervicalFirmness,
    this.cervicalOpening,
    this.temperatureCelsius,
    this.temperatureContext = const [],
    this.weightKg,
    this.heightCm,
    this.sleepHours,
    this.sleepQuality,
    this.energy,
    this.waterMl,
    this.exerciseTypes = const [],
    this.exerciseMinutes,
    this.appetite,
    this.intimacy,
    this.protection,
    this.libido,
    this.pregnancyTest,
    this.ovulationTest,
    this.testNote,
    this.medicineTaken,
    this.medicineName,
    this.medicineDose,
    this.careActions = const [],
    this.padCount,
    this.tamponCount,
    this.cupEmpties,
    this.cupMl,
    this.changeRate,
    this.largeClots,
    this.leaks,
    this.nightChanges,
    this.bleedingMissed,
    this.painContexts = const [],
    this.notes = '',
  }) : _mood = mood,
       _moods = moods,
       _symptomLevels = symptomLevels;

  /// Schema version written by [toJson].
  static const int schemaVersion = 2;

  /// The most moods one day can hold. Enforced by `DailyLogValidator`.
  static const int maxMoods = 8;

  /// The day this log describes (local date, time ignored).
  final DateTime date;

  /// Null = not logged; [FlowIntensity.none] = explicitly no flow.
  final FlowIntensity? flow;

  final String? _mood;
  final List<String> _moods;

  /// Every mood recorded for the day, in the order chosen (multi select, up
  /// to [maxMoods]). Empty = not logged. Legacy and alias labels such as
  /// 'Tense' are kept as stored, and blank entries are never observations.
  ///
  /// A record that holds only the older single `mood` reads as a one-item
  /// list. Options: `catalogueMoodOptions`.
  List<String> get moods {
    final primary = _mood;
    final hasPrimary = primary != null && primary.trim().isNotEmpty;
    if (_moods.isEmpty) {
      return hasPrimary ? List<String>.unmodifiable([primary]) : const [];
    }
    final listed = [
      for (final mood in _moods)
        if (mood.trim().isNotEmpty) mood,
    ];
    if (!hasPrimary || (listed.isNotEmpty && listed.first == primary)) {
      return List<String>.unmodifiable(listed);
    }
    // The primary mood leads and is not repeated; nothing else is touched,
    // so a stored duplicate stays visible to the validator.
    return List<String>.unmodifiable([
      primary,
      for (final mood in listed)
        if (mood != primary) mood,
    ]);
  }

  /// The primary mood: the first of [moods], or null when none is logged.
  /// Kept so single-mood readers, older exports and older app versions keep
  /// working. (A legacy blank value is returned as stored; it is not an
  /// observation.)
  String? get mood {
    final all = moods;
    return all.isEmpty ? _mood : all.first;
  }

  /// Built-in and custom symptom labels, all four catalogue symptom groups.
  final List<String> symptoms;

  final Map<String, int> _symptomLevels;

  /// How strong a symptom was, for those the person said it about: 1 light,
  /// 2 medium, 3 strong, by the label in [symptoms]. A symptom that is not
  /// here was recorded without a strength, which is never read as light.
  ///
  /// Only ever holds symptoms of this day, so taking a symptom out takes its
  /// strength with it.
  Map<String, int> get symptomLevels => _symptomLevels.isEmpty
      ? const {}
      : Map<String, int>.unmodifiable({
          for (final symptom in symptoms)
            if (_symptomLevels[symptom] case final level?
                when level >= 1 && level <= 3)
              symptom: level,
        });

  /// 0–10. 0 = explicitly no pain, null = not logged.
  final int? painLevel;

  /// JSON `painLocation`. Options: `painLocationOptions`.
  final List<String> painLocations;

  /// Optional effect on everyday activities; null is not assessed.
  final String? painInterference;

  final String? discharge;
  final String? cervicalMucus;
  final String? cervicalPosition;
  final String? cervicalFirmness;
  final String? cervicalOpening;

  /// Basal body temperature in degrees Celsius.
  final double? temperatureCelsius;

  /// Measurement context, preserved without changing the recorded temperature.
  final List<String> temperatureContext;

  /// Body weight in kilograms.
  final double? weightKg;

  /// Height in centimetres.
  final double? heightCm;

  /// Hours slept, 0–24.
  final double? sleepHours;

  /// Options: `sleepQualityOptions`.
  final String? sleepQuality;

  /// Options: `energyOptions`.
  final String? energy;

  /// Water drunk in millilitres. 0 = explicitly nothing, null = not logged.
  final int? waterMl;

  /// JSON `exerciseType`. Options: `exerciseTypeOptions`.
  final List<String> exerciseTypes;

  /// Minutes of movement, 0–1440.
  final int? exerciseMinutes;

  /// Options: `appetiteOptions`.
  final String? appetite;

  /// Private. Options: `intimacyOptions`. Never shared or sent to AI.
  final String? intimacy;

  /// Private. Options: `protectionOptions`. Never shared or sent to AI.
  final String? protection;

  /// Private. Options: `libidoOptions`. Never shared or sent to AI.
  final String? libido;

  /// Private. The result as shown on the test, never interpreted.
  /// Options: `testResultOptions`.
  final String? pregnancyTest;

  /// Private. Options: `testResultOptions`.
  final String? ovulationTest;

  /// Private free text about a test, up to 500 characters.
  final String? testNote;

  /// true = taken, false = explicitly not taken, null = not logged.
  final bool? medicineTaken;

  /// Up to 80 characters.
  final String? medicineName;

  /// Dose as prescribed, free text up to 80 characters.
  final String? medicineDose;

  /// Options: `careActionOptions`.
  final List<String> careActions;

  // Bleeding detail. All optional: null is not logged, 0 and false are
  // recorded answers. Counts are kept as entered and never scored.

  /// Pads used, 0 to 60.
  final int? padCount;

  /// Tampons used, 0 to 60.
  final int? tamponCount;

  /// Times a menstrual cup or disc was emptied, 0 to 60.
  final int? cupEmpties;

  /// Millilitres measured in a cup or disc, 0 to 1000.
  final int? cupMl;

  /// How often protection was changed because it was full.
  /// Options: `changeRateOptions`.
  final String? changeRate;

  /// Clots larger than about 2.5 cm.
  final bool? largeClots;

  /// Bleeding through to clothes or bedding.
  final bool? leaks;

  /// Times protection was changed overnight, 0 to 20.
  final int? nightChanges;

  /// Bleeding stopped something planned.
  final bool? bleedingMissed;

  /// What pain came with. Private: may mention sex, so it is left out of
  /// every share and export unless chosen. JSON `painContext`.
  /// Options: `painContextOptions`.
  final List<String> painContexts;

  /// Free text up to 4000 characters. Empty = not logged.
  final String notes;

  /// Returns a copy with the given fields replaced.
  ///
  /// Nullable fields are cleared by passing `null` explicitly, e.g.
  /// `log.copyWith(painLevel: null)`; omitting an argument keeps the value.
  /// List fields are cleared with an empty list. Passing a value of the wrong
  /// type throws a [TypeError].
  ///
  /// Moods: `moods: [...]` replaces every mood (an empty list clears them).
  /// `mood: 'Calm'` is the single-select form and replaces every mood with
  /// that one; `mood: null` clears all moods. When both are passed, [moods]
  /// wins and [mood] is ignored.
  DailyLog copyWith({
    DateTime? date,
    Object? flow = _keep,
    Object? mood = _keep,
    List<String>? moods,
    List<String>? symptoms,
    Map<String, int>? symptomLevels,
    Object? painLevel = _keep,
    List<String>? painLocations,
    Object? painInterference = _keep,
    Object? discharge = _keep,
    Object? cervicalMucus = _keep,
    Object? cervicalPosition = _keep,
    Object? cervicalFirmness = _keep,
    Object? cervicalOpening = _keep,
    Object? temperatureCelsius = _keep,
    List<String>? temperatureContext,
    Object? weightKg = _keep,
    Object? heightCm = _keep,
    Object? sleepHours = _keep,
    Object? sleepQuality = _keep,
    Object? energy = _keep,
    Object? waterMl = _keep,
    List<String>? exerciseTypes,
    Object? exerciseMinutes = _keep,
    Object? appetite = _keep,
    Object? intimacy = _keep,
    Object? protection = _keep,
    Object? libido = _keep,
    Object? pregnancyTest = _keep,
    Object? ovulationTest = _keep,
    Object? testNote = _keep,
    Object? medicineTaken = _keep,
    Object? medicineName = _keep,
    Object? medicineDose = _keep,
    List<String>? careActions,
    Object? padCount = _keep,
    Object? tamponCount = _keep,
    Object? cupEmpties = _keep,
    Object? cupMl = _keep,
    Object? changeRate = _keep,
    Object? largeClots = _keep,
    Object? leaks = _keep,
    Object? nightChanges = _keep,
    Object? bleedingMissed = _keep,
    List<String>? painContexts,
    String? notes,
  }) {
    final String? nextMood;
    final List<String> nextMoods;
    if (moods != null) {
      nextMood = null;
      nextMoods = moods;
    } else if (!identical(mood, _keep)) {
      nextMood = mood as String?;
      nextMoods = const [];
    } else {
      nextMood = _mood;
      nextMoods = _moods;
    }
    return DailyLog(
      date: date ?? this.date,
      flow: _pick<FlowIntensity>(flow, this.flow),
      mood: nextMood,
      moods: nextMoods,
      symptoms: symptoms ?? this.symptoms,
      symptomLevels: symptomLevels ?? this.symptomLevels,
      painLevel: _pick<int>(painLevel, this.painLevel),
      painLocations: painLocations ?? this.painLocations,
      painInterference: _pick<String>(painInterference, this.painInterference),
      discharge: _pick<String>(discharge, this.discharge),
      cervicalMucus: _pick<String>(cervicalMucus, this.cervicalMucus),
      cervicalPosition: _pick<String>(cervicalPosition, this.cervicalPosition),
      cervicalFirmness: _pick<String>(cervicalFirmness, this.cervicalFirmness),
      cervicalOpening: _pick<String>(cervicalOpening, this.cervicalOpening),
      temperatureCelsius:
          _pick<double>(temperatureCelsius, this.temperatureCelsius),
      temperatureContext: temperatureContext ?? this.temperatureContext,
      weightKg: _pick<double>(weightKg, this.weightKg),
      heightCm: _pick<double>(heightCm, this.heightCm),
      sleepHours: _pick<double>(sleepHours, this.sleepHours),
      sleepQuality: _pick<String>(sleepQuality, this.sleepQuality),
      energy: _pick<String>(energy, this.energy),
      waterMl: _pick<int>(waterMl, this.waterMl),
      exerciseTypes: exerciseTypes ?? this.exerciseTypes,
      exerciseMinutes: _pick<int>(exerciseMinutes, this.exerciseMinutes),
      appetite: _pick<String>(appetite, this.appetite),
      intimacy: _pick<String>(intimacy, this.intimacy),
      protection: _pick<String>(protection, this.protection),
      libido: _pick<String>(libido, this.libido),
      pregnancyTest: _pick<String>(pregnancyTest, this.pregnancyTest),
      ovulationTest: _pick<String>(ovulationTest, this.ovulationTest),
      testNote: _pick<String>(testNote, this.testNote),
      medicineTaken: _pick<bool>(medicineTaken, this.medicineTaken),
      medicineName: _pick<String>(medicineName, this.medicineName),
      medicineDose: _pick<String>(medicineDose, this.medicineDose),
      careActions: careActions ?? this.careActions,
      padCount: _pick<int>(padCount, this.padCount),
      tamponCount: _pick<int>(tamponCount, this.tamponCount),
      cupEmpties: _pick<int>(cupEmpties, this.cupEmpties),
      cupMl: _pick<int>(cupMl, this.cupMl),
      changeRate: _pick<String>(changeRate, this.changeRate),
      largeClots: _pick<bool>(largeClots, this.largeClots),
      leaks: _pick<bool>(leaks, this.leaks),
      nightChanges: _pick<int>(nightChanges, this.nightChanges),
      bleedingMissed: _pick<bool>(bleedingMissed, this.bleedingMissed),
      painContexts: painContexts ?? this.painContexts,
      notes: notes ?? this.notes,
    );
  }

  /// True when at least one observation is recorded.
  bool get hasObservations => observationCount > 0;

  /// Number of recorded observations: each non-null single, number or
  /// non-blank text field counts 1, each selected item of a multi-select
  /// counts 1, and non-blank [notes] counts 1. Explicit none, zero and
  /// unknown answers count, because they were recorded. Each of [moods]
  /// counts once; the primary [mood] is one of them and is not counted again.
  int get observationCount {
    var count = temperatureContext.length + symptoms.length +
        moods.length +
        painLocations.length +
        exerciseTypes.length +
        careActions.length +
        painContexts.length;
    for (final value in <Object?>[
      flow,
      painLevel,
      painInterference,
      discharge,
      cervicalMucus,
      cervicalPosition,
      cervicalFirmness,
      cervicalOpening,
      temperatureCelsius,
      weightKg,
      heightCm,
      sleepHours,
      sleepQuality,
      energy,
      waterMl,
      exerciseMinutes,
      appetite,
      intimacy,
      protection,
      libido,
      pregnancyTest,
      ovulationTest,
      testNote,
      medicineTaken,
      medicineName,
      medicineDose,
      padCount,
      tamponCount,
      cupEmpties,
      cupMl,
      changeRate,
      largeClots,
      leaks,
      nightChanges,
      bleedingMissed,
      notes,
    ]) {
      if (value == null) continue;
      if (value is String && value.trim().isEmpty) continue;
      count++;
    }
    return count;
  }

  Map<String, Object?> toJson() {
    return {
      'schema': schemaVersion,
      'date': date.toIso8601String(),
      'flow': flow?.name,
      // The primary mood, written for app versions that predate `moods`.
      'mood': mood,
      'moods': moods,
      'symptoms': symptoms,
      'symptomLevels': symptomLevels,
      'painLevel': painLevel,
      'painLocation': painLocations,
      'painInterference': painInterference,
      'discharge': discharge,
      'cervicalMucus': cervicalMucus,
      'cervicalPosition': cervicalPosition,
      'cervicalFirmness': cervicalFirmness,
      'cervicalOpening': cervicalOpening,
      'temperatureCelsius': temperatureCelsius,
      'temperatureContext': temperatureContext,
      'weightKg': weightKg,
      'heightCm': heightCm,
      'sleepHours': sleepHours,
      'sleepQuality': sleepQuality,
      'energy': energy,
      'waterMl': waterMl,
      'exerciseType': exerciseTypes,
      'exerciseMinutes': exerciseMinutes,
      'appetite': appetite,
      'intimacy': intimacy,
      'protection': protection,
      'libido': libido,
      'pregnancyTest': pregnancyTest,
      'ovulationTest': ovulationTest,
      'testNote': testNote,
      'medicineTaken': medicineTaken,
      'medicineName': medicineName,
      'medicineDose': medicineDose,
      'careActions': careActions,
      'padCount': padCount,
      'tamponCount': tamponCount,
      'cupEmpties': cupEmpties,
      'cupMl': cupMl,
      'changeRate': changeRate,
      'largeClots': largeClots,
      'leaks': leaks,
      'nightChanges': nightChanges,
      'bleedingMissed': bleedingMissed,
      'painContext': painContexts,
      'notes': notes,
    };
  }

  /// Reads a stored or exported log.
  ///
  /// A record without `schema`, or with `schema: 1`, was written by the old
  /// log screen, which saved `painLevel: 0`, `waterMl: 0` and
  /// `medicineTaken: false` whether or not the person recorded them. Those
  /// defaults are not observations, so they are read as not logged (`null`).
  /// Every other legacy value is kept. Schema-2 records are read as stored.
  /// A record with `mood` but no `moods` (any record written before
  /// multi-mood) reads as that one mood; if both are present and disagree,
  /// both are kept with `mood` first.
  /// Unknown keys are ignored. Throws [FormatException] (or [ArgumentError]
  /// for an unknown flow) when a known key holds the wrong type.
  factory DailyLog.fromJson(Map<String, Object?> json) {
    final rawSchema = json['schema'];
    final int schema;
    if (rawSchema == null) {
      schema = 1;
    } else if (rawSchema is int &&
        rawSchema >= 1 &&
        rawSchema <= schemaVersion) {
      schema = rawSchema;
    } else if (rawSchema is int && rawSchema > schemaVersion) {
      throw FormatException(
        'DailyLog.schema is newer than this app supports',
        rawSchema,
      );
    } else {
      throw FormatException(
        'DailyLog.schema must be a supported positive integer',
        rawSchema,
      );
    }
    final legacy = schema < schemaVersion;

    var painLevel = _readInt(json, 'painLevel');
    var waterMl = _readInt(json, 'waterMl');
    var medicineTaken = _readBool(json, 'medicineTaken');
    if (legacy) {
      if (painLevel == 0) painLevel = null;
      if (waterMl == 0) waterMl = null;
      if (medicineTaken == false) medicineTaken = null;
    }

    final rawDate = json['date'];
    if (rawDate is! String) {
      throw FormatException('DailyLog.date must be an ISO date', rawDate);
    }
    final flowName = _readString(json, 'flow');

    return DailyLog(
      date: DateTime.parse(rawDate),
      flow: flowName == null ? null : FlowIntensity.values.byName(flowName),
      mood: _readString(json, 'mood'),
      moods: _readStrings(json, 'moods'),
      symptoms: _readStrings(json, 'symptoms'),
      symptomLevels: _readLevels(json, 'symptomLevels'),
      painLevel: painLevel,
      painLocations: _readStrings(json, 'painLocation'),
      painInterference: _readString(json, 'painInterference'),
      discharge: _readString(json, 'discharge'),
      cervicalMucus: _readString(json, 'cervicalMucus'),
      cervicalPosition: _readString(json, 'cervicalPosition'),
      cervicalFirmness: _readString(json, 'cervicalFirmness'),
      cervicalOpening: _readString(json, 'cervicalOpening'),
      temperatureCelsius: _readDouble(json, 'temperatureCelsius'),
      temperatureContext: _readStrings(json, 'temperatureContext'),
      weightKg: _readDouble(json, 'weightKg'),
      heightCm: _readDouble(json, 'heightCm'),
      sleepHours: _readDouble(json, 'sleepHours'),
      sleepQuality: _readString(json, 'sleepQuality'),
      energy: _readString(json, 'energy'),
      waterMl: waterMl,
      exerciseTypes: _readStrings(json, 'exerciseType'),
      exerciseMinutes: _readInt(json, 'exerciseMinutes'),
      appetite: _readString(json, 'appetite'),
      intimacy: _readString(json, 'intimacy'),
      protection: _readString(json, 'protection'),
      libido: _readString(json, 'libido'),
      pregnancyTest: _readString(json, 'pregnancyTest'),
      ovulationTest: _readString(json, 'ovulationTest'),
      testNote: _readString(json, 'testNote'),
      medicineTaken: medicineTaken,
      medicineName: _readString(json, 'medicineName'),
      medicineDose: _readString(json, 'medicineDose'),
      careActions: _readStrings(json, 'careActions'),
      padCount: _readInt(json, 'padCount'),
      tamponCount: _readInt(json, 'tamponCount'),
      cupEmpties: _readInt(json, 'cupEmpties'),
      cupMl: _readInt(json, 'cupMl'),
      changeRate: _readString(json, 'changeRate'),
      largeClots: _readBool(json, 'largeClots'),
      leaks: _readBool(json, 'leaks'),
      nightChanges: _readInt(json, 'nightChanges'),
      bleedingMissed: _readBool(json, 'bleedingMissed'),
      painContexts: _readStrings(json, 'painContext'),
      notes: _readString(json, 'notes') ?? '',
    );
  }

  static String? _readString(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value == null || value is String) return value as String?;
    throw FormatException('DailyLog.$key must be text', value);
  }

  static int? _readInt(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is int) return value;
    if (value is double && value.isFinite && value == value.truncate()) {
      return value.toInt();
    }
    throw FormatException('DailyLog.$key must be a whole number', value);
  }

  static double? _readDouble(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is num) return value.toDouble();
    throw FormatException('DailyLog.$key must be a number', value);
  }

  static bool? _readBool(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value == null || value is bool) return value as bool?;
    throw FormatException('DailyLog.$key must be true or false', value);
  }

  static List<String> _readStrings(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value == null) return const [];
    if (value is List && value.every((item) => item is String)) {
      return List<String>.unmodifiable(value.cast<String>());
    }
    throw FormatException('DailyLog.$key must be a list of text', value);
  }

  static Map<String, int> _readLevels(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value == null) return const {};
    if (value is Map &&
        value.keys.every((name) => name is String) &&
        value.values.every((level) => level is int)) {
      return Map<String, int>.unmodifiable(value.cast<String, int>());
    }
    throw FormatException('DailyLog.$key must be whole numbers by name', value);
  }
}

class CyclePreferences {
  const CyclePreferences({
    this.averageCycleLength = 28,
    this.averagePeriodLength = 5,
    this.lutealPhaseLength = 13,
    this.lutealPhaseLengthChosen = false,
    this.remindersEnabled = true,
    this.periodReminderEnabled = true,
    this.ovulationReminderEnabled = false,
    this.dailyLogReminderEnabled = false,
    this.pillReminderEnabled = false,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.profileName = '',
    this.profileBirthYear,
    this.goal = TrackingGoal.trackPeriods,
    this.onboardingCompleted = false,
  });

  final int averageCycleLength;
  final int averagePeriodLength;
  /// Days from ovulation to the next period used by forecasts until the
  /// person's own LH tests or temperature rises say otherwise. 13 by default:
  /// published luteal means are 12.4-12.8 days, and a fixed 14 is not
  /// supported by the evidence (see ovulation_signals.dart).
  final int lutealPhaseLength;

  /// True when the person set [lutealPhaseLength] themselves. False means it
  /// is the typical value, which their own signals may replace.
  final bool lutealPhaseLengthChosen;
  final bool remindersEnabled;
  final bool periodReminderEnabled;
  final bool ovulationReminderEnabled;
  final bool dailyLogReminderEnabled;
  final bool pillReminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String profileName;
  final int? profileBirthYear;
  final TrackingGoal goal;
  final bool onboardingCompleted;

  CyclePreferences copyWith({
    int? averageCycleLength,
    int? averagePeriodLength,
    int? lutealPhaseLength,
    bool? lutealPhaseLengthChosen,
    bool? remindersEnabled,
    bool? periodReminderEnabled,
    bool? ovulationReminderEnabled,
    bool? dailyLogReminderEnabled,
    bool? pillReminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    String? profileName,
    int? profileBirthYear,
    TrackingGoal? goal,
    bool? onboardingCompleted,
  }) {
    return CyclePreferences(
      averageCycleLength: averageCycleLength ?? this.averageCycleLength,
      averagePeriodLength: averagePeriodLength ?? this.averagePeriodLength,
      lutealPhaseLength: lutealPhaseLength ?? this.lutealPhaseLength,
      // Setting a luteal length is a choice; carrying it over is not.
      lutealPhaseLengthChosen: lutealPhaseLengthChosen ??
          (lutealPhaseLength != null || this.lutealPhaseLengthChosen),
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      periodReminderEnabled:
          periodReminderEnabled ?? this.periodReminderEnabled,
      ovulationReminderEnabled:
          ovulationReminderEnabled ?? this.ovulationReminderEnabled,
      dailyLogReminderEnabled:
          dailyLogReminderEnabled ?? this.dailyLogReminderEnabled,
      pillReminderEnabled: pillReminderEnabled ?? this.pillReminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      profileName: profileName ?? this.profileName,
      profileBirthYear: profileBirthYear ?? this.profileBirthYear,
      goal: goal ?? this.goal,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'averageCycleLength': averageCycleLength,
      'averagePeriodLength': averagePeriodLength,
      'lutealPhaseLength': lutealPhaseLength,
      'lutealPhaseLengthChosen': lutealPhaseLengthChosen,
      'remindersEnabled': remindersEnabled,
      'periodReminderEnabled': periodReminderEnabled,
      'ovulationReminderEnabled': ovulationReminderEnabled,
      'dailyLogReminderEnabled': dailyLogReminderEnabled,
      'pillReminderEnabled': pillReminderEnabled,
      'reminderHour': reminderHour,
      'reminderMinute': reminderMinute,
      'profileName': profileName,
      'profileBirthYear': profileBirthYear,
      'goal': goal.name,
      'onboardingCompleted': onboardingCompleted,
    };
  }

  factory CyclePreferences.fromJson(Map<String, Object?> json) {
    // Records written before the marker existed always stored a luteal
    // length, and 14 was the untouched default. Any other value was set by
    // the person; 14 is read as "not chosen" and replaced by the typical 13.
    final storedLuteal = json['lutealPhaseLength'] as int?;
    final storedChosen = json['lutealPhaseLengthChosen'] as bool?;
    final lutealChosen =
        storedChosen ?? (storedLuteal != null && storedLuteal != 14);
    final luteal = storedChosen != null
        ? (storedLuteal ?? 13)
        : (lutealChosen ? storedLuteal! : 13);
    return CyclePreferences(
      averageCycleLength: json['averageCycleLength'] as int? ?? 28,
      averagePeriodLength: json['averagePeriodLength'] as int? ?? 5,
      lutealPhaseLength: luteal,
      lutealPhaseLengthChosen: lutealChosen,
      remindersEnabled: json['remindersEnabled'] as bool? ?? true,
      periodReminderEnabled: json['periodReminderEnabled'] as bool? ?? true,
      ovulationReminderEnabled:
          json['ovulationReminderEnabled'] as bool? ?? false,
      dailyLogReminderEnabled:
          json['dailyLogReminderEnabled'] as bool? ?? false,
      pillReminderEnabled: json['pillReminderEnabled'] as bool? ?? false,
      reminderHour: json['reminderHour'] as int? ?? 9,
      reminderMinute: json['reminderMinute'] as int? ?? 0,
      profileName: json['profileName'] as String? ?? '',
      profileBirthYear: json['profileBirthYear'] as int?,
      goal: TrackingGoal.values.firstWhere(
        (goal) => goal.name == json['goal'],
        orElse: () => TrackingGoal.trackPeriods,
      ),
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
    );
  }
}

/// One projected future cycle. Used for the multi-month calendar overlay and
/// the "plan ahead" view, where a single next-period estimate isn't enough.
class CycleForecast {
  const CycleForecast({
    required this.cycleNumber,
    required this.periodStart,
    required this.periodEnd,
    required this.ovulationDate,
    required this.fertileWindowStart,
    required this.fertileWindowEnd,
    required this.pmsWindowStart,
    required this.pmsWindowEnd,
    this.rangeDays = 0,
    DateTime? earliest,
    DateTime? latest,
  }) : _earliest = earliest,
       _latest = latest;

  /// 1 = the next period, 2 = the one after, and so on.
  final int cycleNumber;

  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime ovulationDate;
  final DateTime fertileWindowStart;
  final DateTime fertileWindowEnd;
  final DateTime pmsWindowStart;
  final DateTime pmsWindowEnd;

  /// The larger distance from [periodStart] to an end of its 80% range. Grows
  /// with each cycle ahead. Zero for forecasts that carry no range.
  final int rangeDays;

  final DateTime? _earliest;
  final DateTime? _latest;

  /// Six days, the five before ovulation and the day itself (Wilcox 1995).
  DateTime get likelyFertileStart => addCalendarDays(ovulationDate, -5);
  DateTime get likelyFertileEnd => ovulationDate;

  DateTime get periodStartEarliest =>
      _earliest ?? addCalendarDays(periodStart, -rangeDays);
  DateTime get periodStartLatest =>
      _latest ?? addCalendarDays(periodStart, rangeDays);
}

/// A recorded interval so long that a period in it probably went unlogged.
/// Ask about it: add the missing period, or confirm it really was that long
/// (`CycleTrackerController.confirmCycleLength`). Never edited silently.
class MissedPeriodGap {
  const MissedPeriodGap({
    required this.eventId,
    required this.from,
    required this.to,
  });

  /// The period that opens the interval.
  final String eventId;
  final DateTime from;
  final DateTime to;

  int get days => calendarDaysBetween(from, to);
}

class CyclePrediction {
  const CyclePrediction({
    required this.nextPeriodStart,
    required this.nextPeriodEnd,
    required this.ovulationDate,
    required this.fertileWindowStart,
    required this.fertileWindowEnd,
    required this.averageCycleLength,
    required this.averagePeriodLength,
    required this.confidence,
    required this.isIrregular,
    required this.cycleDay,
    required this.daysUntilPeriod,
    required this.phase,
    required this.isLate,
    required this.daysLate,
    this.pmsWindowStart,
    this.pmsWindowEnd,
    this.cycleLengthVariation = 0,
    this.cyclesTracked = 0,
    this.excludedCycles = 0,
    this.shortestCycle,
    this.longestCycle,
    this.upcomingCycles = const [],
    this.nextPeriodEarliest,
    this.nextPeriodLatest,
    this.periodRangeDays = 0,
    this.lutealLength = kTypicalLutealDays,
    this.lutealSource = LutealSource.typical,
    this.lutealObservations = 0,
    this.ovulationSource = OvulationSource.calendar,
    this.currentCycleLength,
    this.cyclesUsed = 0,
    this.outlierCycles = 0,
    this.originalPeriodStart,
    this.originalPeriodLatest,
    this.likelyFertileStart,
    this.likelyFertileEnd,
    this.ovulationEvidenceDate,
    this.missedPeriodGaps = const [],
    this.missedLogProbability = 0,
    this.isTimingUnknown = false,
    this.days,
  });

  /// The day first expected for this cycle, before any day passed without a
  /// period. [nextPeriodStart] moves on as days are ruled out; this stays.
  final DateTime? originalPeriodStart;

  /// The end of the range first expected. The period is late after it.
  final DateTime? originalPeriodLatest;

  /// The six days most likely to be fertile, inside the wider window.
  final DateTime? likelyFertileStart;
  final DateTime? likelyFertileEnd;

  /// The logged day behind a dated ovulation: the positive test, or the first
  /// high temperature.
  final DateTime? ovulationEvidenceDate;

  /// Past gaps that probably hide a period nobody logged.
  final List<MissedPeriodGap> missedPeriodGaps;

  /// Chance that the period now expected already came and was not logged. Use
  /// it to ask, never to assert, and never share it.
  final double missedLogProbability;

  /// The records no longer support a date: a period was probably missed, or
  /// cycles vary too much. Show [timingUnknownReason], not a countdown.
  final bool isTimingUnknown;

  /// The chance of each coming day. Null when nothing can be said.
  final DayProbabilities? days;

  /// One sentence for the place a date would have been.
  String? get timingUnknownReason => !isTimingUnknown
      ? null
      : missedLogProbability >= 0.5 || days == null
      ? 'It has been a while since your last recorded period. If one came, '
            'add it to restart your estimates.'
      : 'Your recent cycles vary too much to estimate a date right now.';

  /// First and last day of the range the next period most likely starts in
  /// (a nominal 80% interval from the person's own cycle variability; wider
  /// with little history). Null on predictions built without a range.
  final DateTime? nextPeriodEarliest;
  final DateTime? nextPeriodLatest;

  /// ± days of that range around [nextPeriodStart].
  final int periodRangeDays;

  /// Luteal length (days from ovulation to the period) this forecast used.
  final int lutealLength;
  final LutealSource lutealSource;

  /// Personal LH/temperature observations behind a learned [lutealLength].
  final int lutealObservations;

  /// What dated this cycle's ovulation: the calendar, or a logged signal.
  final OvulationSource ovulationSource;

  /// Expected length of the cycle in progress. Differs from
  /// [averageCycleLength] when this cycle's own LH test or temperature rise
  /// moved the estimate. Null on hand-built predictions.
  final int? currentCycleLength;

  /// Recent included cycles that set the estimate, after outliers.
  final int cyclesUsed;

  /// Recent cycles set aside as unusual for the estimate (still recorded).
  final int outlierCycles;

  DateTime get periodRangeStart => nextPeriodEarliest ?? nextPeriodStart;
  DateTime get periodRangeEnd => nextPeriodLatest ?? nextPeriodStart;
  bool get hasRange => periodRangeDays > 0;

  /// Length of the cycle in progress, for layout.
  int get expectedCurrentCycleLength =>
      currentCycleLength ?? averageCycleLength;

  /// True once today is past even the latest day of the range first
  /// expected. The range itself moves on as days pass without a period, so
  /// [originalPeriodLatest] is the one to compare with.
  bool isBeyondRange(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    return t.isAfter(originalPeriodLatest ?? periodRangeEnd);
  }

  /// Plain words for where the ovulation estimate came from.
  String get ovulationBasis => switch (ovulationSource) {
        OvulationSource.calendar => lutealSource == LutealSource.learned
            ? 'Estimated from your next period and your own luteal length '
                '($lutealLength days, from $lutealObservations '
                '${lutealObservations == 1 ? 'cycle' : 'cycles'} with an '
                'LH test or temperature rise).'
            : lutealSource == LutealSource.yourSetting
                ? 'Estimated from your next period and the $lutealLength-day '
                    'luteal length you set.'
                : 'Estimated from your next period minus a typical '
                    '$lutealLength-day luteal phase. Logging LH tests or '
                    'basal temperature lets CycleCare learn yours.',
        OvulationSource.lhTest =>
          'Estimated as the day after your first positive LH test this cycle. '
              'A positive test does not confirm ovulation.',
        OvulationSource.temperatureRise =>
          'Estimated as the day before your sustained temperature rise this '
              'cycle. A temperature pattern does not confirm ovulation.',
      };

  final DateTime nextPeriodStart;
  final DateTime nextPeriodEnd;
  final DateTime ovulationDate;
  final DateTime fertileWindowStart;
  final DateTime fertileWindowEnd;
  final int averageCycleLength;
  final int averagePeriodLength;
  final double confidence;
  final bool isIrregular;
  final int cycleDay;
  final int daysUntilPeriod;
  final String phase;
  final bool isLate;
  final int daysLate;

  /// Start of the expected premenstrual window. Null when there is no forecast
  /// to hang it off.
  final DateTime? pmsWindowStart;

  /// Last day before the expected period.
  final DateTime? pmsWindowEnd;

  /// Standard deviation of observed cycle lengths, in days. The number behind
  /// [isIrregular] — surfaced so the UI can explain *how* variable a cycle is
  /// rather than just flagging it.
  final double cycleLengthVariation;

  /// How many complete cycles the prediction is based on.
  final int cyclesTracked;
  final int excludedCycles;

  String get estimateBasis => cyclesTracked == 0
      ? 'Based on the cycle length in your settings. No completed cycles yet.'
      : 'Based on $cyclesTracked completed '
          '${cyclesTracked == 1 ? 'cycle' : 'cycles'} you recorded.';

  String get variationSummary => cyclesTracked < 2
      ? 'Two completed cycles are needed to see how much yours vary.'
      : 'Your cycles ranged from $shortestCycle to $longestCycle days.';

  String get estimateExplanation => [
        estimateBasis,
        variationSummary,
        if (excludedCycles > 0)
          '$excludedCycles excluded '
              '${excludedCycles == 1 ? 'cycle was' : 'cycles were'} not used.',
        if (outlierCycles > 0)
          '$outlierCycles unusually long '
              '${outlierCycles == 1 ? 'gap was' : 'gaps were'} set aside, '
              'because a period may not have been logged.',
        if (isTimingUnknown)
          timingUnknownReason!
        else if (hasRange)
          'About four in five periods should start between '
              '${shortDate(periodRangeStart)} and '
              '${shortDate(periodRangeEnd)}.',
        if (ovulationSource != OvulationSource.calendar)
          'This cycle\'s ${ovulationSource.label} also informs the date.',
        'These are estimates, not a clinically validated probability, and '
            'never a contraceptive guide.',
      ].join(' ');

  final int? shortestCycle;
  final int? longestCycle;

  /// Projected future cycles, nearest first.
  final List<CycleForecast> upcomingCycles;

  /// Typed accessor for [phase].
  CyclePhase get currentPhase => CyclePhase.fromLabel(phase);

  /// True while today falls inside the premenstrual window.
  bool isPmsOn(DateTime day) {
    final start = pmsWindowStart;
    final end = pmsWindowEnd;
    if (start == null || end == null) return false;
    final target = DateTime(day.year, day.month, day.day);
    return !target.isBefore(start) && !target.isAfter(end);
  }

  /// Days until the premenstrual window opens; negative once inside it.
  int? daysUntilPms(DateTime from) {
    final start = pmsWindowStart;
    if (start == null) return null;
    return calendarDaysBetween(from, start);
  }

  /// Plain-language confidence bucket, so the UI never shows a bare percentage
  /// that implies more precision than the model has.
  String get confidenceLabel {
    if (cyclesTracked < 2) return 'Learning';
    if (hasRange) {
      // Estimates settle at about three to four logged cycles (Soumpasis
      // 2020), so fewer stays low whatever the spread looks like.
      if (isTimingUnknown ||
          (cyclesTracked < 4 && ovulationSource == OvulationSource.calendar)) {
        return 'Low';
      }
      final width = calendarDaysBetween(periodRangeStart, periodRangeEnd) + 1;
      if (width <= 5) return 'High';
      if (width <= 9) return 'Moderate';
      return 'Low';
    }
    if (confidence >= 0.8) return 'High';
    if (confidence >= 0.6) return 'Moderate';
    return 'Low';
  }
}
