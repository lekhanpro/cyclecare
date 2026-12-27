import '../../../core/utils/calendar_day.dart';
import 'cycle_models.dart';
import 'logging_catalog.dart';
import 'tracking_options.dart';

// ─────────────────────────────────────────────────────────────────────────────
// How the catalogue is arranged for one person
//
// The catalogue says what can be recorded. This file says what to offer first:
// families that make a long list readable, the order of the groups, what the
// person records often, and what a search finds. Pure functions, no storage.
// ─────────────────────────────────────────────────────────────────────────────

/// One option of one field: the smallest thing a tap can record.
class LogPick {
  const LogPick(this.field, this.option);

  final LogField field;
  final LogOption option;

  /// Stored in favourites. Labels are stored values and never renamed.
  String get id => '${field.id}|${option.label}';

  @override
  bool operator ==(Object other) => other is LogPick && other.id == id;

  @override
  int get hashCode => id.hashCode;

  static LogPick? tryParse(String id) {
    final split = id.indexOf('|');
    if (split < 0) return null;
    return of(id.substring(0, split), id.substring(split + 1));
  }

  static LogPick? of(String fieldId, String label) {
    final field = LoggingCatalog.field(fieldId);
    for (final option in field?.options ?? const <LogOption>[]) {
      if (option.label == label) return LogPick(field!, option);
    }
    return null;
  }
}

class LogFamily {
  const LogFamily(this.title, this.picks);
  final String title;
  final List<LogPick> picks;
}

/// Every catalogue mood in exactly one family, each a card of its own on the
/// log, so 54 of them are never one wall.
const Map<String, List<String>> _moodFamilies = {
  'Good': [
    'Happy',
    'Excited',
    'Hopeful',
    'Confident',
    'Proud',
    'Satisfied',
    'Accomplished',
    'Playful',
    'Silly',
    'Energetic',
    'Hyped',
    'In love',
    'Sexy',
    'Horny',
  ],
  'Calm': [
    'Calm',
    'Peaceful',
    'Relaxed',
    'Normal',
    'Focused',
    'Assertive',
    'Pensive',
    'Indifferent',
    'Smug',
  ],
  'Low': [
    'Sad',
    'Lonely',
    'Disappointed',
    'Insecure',
    'Ashamed',
    'Depressed',
    'Tormented',
    'Bored',
  ],
  'Tense': [
    'Anxious',
    'Worried',
    'Stressed',
    'Tension',
    'Panicky',
    'Irritable',
    'Impatient',
    'Frustrated',
    'Angry',
    'Grumpy',
    'Cranky',
    'Jealous',
  ],
  'Tired': ['Tired', 'Sleepy', 'Exhausted', 'Ill'],
  'Mixed': [
    'Mood swings',
    'Sensitive',
    'Emotional',
    'Surprised',
    'Stunned',
    'Confusion',
    'Weird',
  ],
};

final List<LogFamily> moodFamilies = [
  for (final MapEntry(:key, :value) in _moodFamilies.entries)
    LogFamily(key, [for (final label in value) LogPick.of('mood', label)!]),
];

const Map<String, String> _symptomFamilies = {
  'symptomsBody': 'Body',
  'symptomsDigestion': 'Digestion',
  'symptomsSkin': 'Skin and hair',
  'symptomsRest': 'Sleep and energy',
};

final List<LogFamily> symptomFamilies = [
  for (final MapEntry(:key, :value) in _symptomFamilies.entries)
    LogFamily(value, [
      for (final option in LoggingCatalog.field(key)!.options)
        LogPick(LoggingCatalog.field(key)!, option),
    ]),
];

/// Offered to someone with no history of their own yet.
const List<(String, String)> _common = [
  ('symptomsBody', 'Cramps'),
  ('symptomsBody', 'Headache'),
  ('symptomsRest', 'Fatigue'),
  ('symptomsDigestion', 'Bloating'),
  ('mood', 'Calm'),
  ('mood', 'Irritable'),
  ('symptomsBody', 'Tender breasts'),
  ('mood', 'Tired'),
];

LogPick? symptomPick(String label) {
  for (final id in _symptomFamilies.keys) {
    if (LogPick.of(id, label) case final pick?) return pick;
  }
  return null;
}

/// Groups about sex, tests and fertility, and the person's own words. They can
/// be hidden together before the phone is used around other people.
const Set<String> privateLogGroups = {
  'fertility',
  'intimacy',
  'tests',
  'personal',
};

/// [log] as it may be shown by name while private sections are hidden: the
/// person's own tags, which live among the symptoms, are left out. Every
/// screen that names symptoms from many days (quick picks, outlooks, Insights,
/// the cycle review) reads its days through this.
DailyLog visibleLog(DailyLog log, {required bool hidePrivate}) {
  if (!hidePrivate || !log.symptoms.any(isCustomTag)) return log;
  final shown = [
    for (final symptom in log.symptoms)
      if (!isCustomTag(symptom)) symptom,
  ];
  return log.copyWith(
    symptoms: shown,
    symptomLevels: {
      for (final MapEntry(:key, :value) in log.symptomLevels.entries)
        if (!isCustomTag(key)) key: value,
    },
  );
}

/// [visibleLog] for each of [logs].
List<DailyLog> visibleLogs(
  Iterable<DailyLog> logs, {
  required bool hidePrivate,
}) => [for (final log in logs) visibleLog(log, hidePrivate: hidePrivate)];

LogGroup? logGroupOf(String fieldId) {
  for (final group in LoggingCatalog.groups) {
    if (group.fields.any((field) => field.id == fieldId)) return group;
  }
  return null;
}

/// The groups in the order worth offering them, for someone who has not
/// arranged them. Flow leads wherever a period may come; the goal comes next,
/// then whatever the person's conditions make worth recording.
List<LogGroup> suggestedLogGroups({
  required TrackingGoal goal,
  Set<String> conditionFields = const {},
}) {
  const flowFirst = ['flow', 'mood', 'symptoms', 'pain'];
  final lead = switch (goal) {
    TrackingGoal.trackPeriods => flowFirst,
    TrackingGoal.tryingToConceive => const [
      'flow',
      'tests',
      'body',
      'fertility',
      'intimacy',
      'mood',
      'symptoms',
    ],
    TrackingGoal.pregnancy => const [
      'symptoms',
      'mood',
      'rest',
      'flow',
      'pain',
      'medication',
    ],
    TrackingGoal.perimenopause => const [
      'flow',
      'symptoms',
      'rest',
      'mood',
      'medication',
    ],
    TrackingGoal.symptomWellness => const [
      'symptoms',
      'mood',
      'pain',
      'rest',
      'flow',
    ],
  };
  final conditionGroups = {
    for (final id in conditionFields) ?logGroupOf(id)?.id,
  };
  final order = <String>{
    // Whatever comes first for the goal stays first.
    lead.first,
    for (final group in LoggingCatalog.groups)
      if (conditionGroups.contains(group.id)) group.id,
    ...lead,
    for (final group in LoggingCatalog.groups) group.id,
  };
  final byId = {for (final group in LoggingCatalog.groups) group.id: group};
  return [for (final id in order) byId[id]!];
}

/// How many days back "often used" looks.
const int kUsualWindowDays = 90;

/// What was recorded most in the [kUsualWindowDays] days before [day], most
/// days first. The day itself is left out, so tiles never move under a finger.
///
/// [logs] must be newest first, which is how the tracker keeps them.
List<LogPick> usualPicks(
  List<DailyLog> logs, {
  required DateTime day,
  required Iterable<LogField> fields,
  int atLeast = 2,
}) {
  final counts = <LogPick, int>{};
  final byField = {
    for (final field in fields)
      field: {
        for (final option in field.options)
          option.value: LogPick(field, option),
      },
  };
  for (final log in logs) {
    final ago = calendarDaysBetween(log.date, day);
    if (ago <= 0) continue;
    if (ago > kUsualWindowDays) break;
    for (final MapEntry(key: field, value: options) in byField.entries) {
      final value = field.binding.read(log);
      for (final item in value is List ? value : [value]) {
        final known = item is String
            ? canonicalOption(field.jsonKey, item)
            : item;
        if (options[known] case final pick?) {
          counts[pick] = (counts[pick] ?? 0) + 1;
        }
      }
    }
  }
  final picks = [
    for (final MapEntry(:key, :value) in counts.entries)
      if (value >= atLeast) key,
  ];
  final seen = {for (final (i, pick) in counts.keys.indexed) pick: i};
  picks.sort((a, b) {
    final byCount = counts[b]!.compareTo(counts[a]!);
    return byCount != 0 ? byCount : seen[a]!.compareTo(seen[b]!);
  });
  return picks;
}

/// Why [LikelyPicks] offers what it does.
enum LikelyReason {
  /// Recorded around this day of earlier cycles.
  pattern,

  /// Recorded often lately.
  usual,

  /// Common, or suggested by a condition. Says nothing about the person.
  common,
}

class LikelyPicks {
  const LikelyPicks(this.picks, this.reason);
  final List<LogPick> picks;

  /// The strongest reason among them.
  final LikelyReason reason;
}

/// What is offered as likely: how someone feels and what they do, never flow,
/// measurements or anything private.
const List<String> _likelyFields = [
  'symptomsBody',
  'symptomsDigestion',
  'symptomsRest',
  'symptomsSkin',
  'mood',
  'energy',
  'exerciseType',
  'careActions',
];

/// The few things most likely wanted on [day], four or eight of them.
///
/// First what was recorded within a day of the same [cycleDay] in at least two
/// of the last six cycles, then what is recorded often, then what conditions
/// [suggested], then common ones. The day itself is left out, so nothing moves
/// under a finger. [starts] are period starts in any order; without a
/// [cycleDay] (a pregnancy, no period yet) there is no pattern to use.
///
/// [logs] must be newest first, which is how the tracker keeps them.
LikelyPicks likelyPicks(
  List<DailyLog> logs, {
  required DateTime day,
  int? cycleDay,
  Iterable<DateTime> starts = const [],
  Set<String> suggested = const {},
  bool Function(LogField field)? allowed,
}) {
  final fields = [
    for (final id in _likelyFields)
      if (LoggingCatalog.field(id) case final field?
          when allowed?.call(field) ?? true)
        field,
  ];
  final picks = <LogPick>{};
  void add(LogPick pick) {
    if (picks.length >= 8 || !fields.contains(pick.field)) return;
    // Of answers that exclude each other, only the likeliest.
    if (pick.field.kind != LogFieldKind.multi &&
        picks.any((other) => other.field == pick.field)) {
      return;
    }
    picks.add(pick);
  }

  if (cycleDay != null) {
    final past = [
      for (final start in {for (final s in starts) calendarDay(s)})
        if (calendarDaysBetween(start, day) >= cycleDay) start,
    ]..sort((a, b) => b.compareTo(a));
    final cycles = <LogPick, Set<DateTime>>{};
    for (final start in past.take(6)) {
      final middle = addCalendarDays(start, cycleDay - 1);
      for (final log in logs) {
        final off = calendarDaysBetween(middle, log.date);
        if (off > 1 || calendarDaysBetween(log.date, day) <= 0) continue;
        if (off < -1) break;
        for (final pick in _recorded(log, fields)) {
          (cycles[pick] ??= {}).add(start);
        }
      }
    }
    final often = [
      for (final MapEntry(:key, :value) in cycles.entries)
        if (value.length >= 2) key,
    ];
    final order = {for (final (i, pick) in often.indexed) pick: i};
    // How someone feels, before what they do nearly every day.
    int kind(LogPick pick) =>
        pick.field.id == 'mood' || pick.field.jsonKey == 'symptoms' ? 0 : 1;
    often.sort((a, b) {
      if (kind(a) != kind(b)) return kind(a).compareTo(kind(b));
      final byCount = cycles[b]!.length.compareTo(cycles[a]!.length);
      return byCount != 0 ? byCount : order[a]!.compareTo(order[b]!);
    });
    often.forEach(add);
  }
  var reason = picks.isEmpty ? LikelyReason.common : LikelyReason.pattern;
  usualPicks(logs, day: day, fields: fields, atLeast: 3).forEach(add);
  if (picks.isNotEmpty && reason == LikelyReason.common) {
    reason = LikelyReason.usual;
  }
  final own = picks.length;
  for (final label in suggested) {
    if (symptomPick(label) case final pick?) add(pick);
  }
  for (final (field, label) in _common) {
    add(LogPick.of(field, label)!);
  }
  return LikelyPicks(
    picks.take(own > 4 || suggested.length > 2 ? 8 : 4).toList(),
    reason,
  );
}

Iterable<LogPick> _recorded(DailyLog log, List<LogField> fields) sync* {
  for (final field in fields) {
    final value = field.binding.read(log);
    for (final item in value is List ? value : [value]) {
      if (item is! String) continue;
      final pick = LogPick.of(field.id, canonicalOption(field.jsonKey, item));
      if (pick != null) yield pick;
    }
  }
}

/// Fields "Same as yesterday" copies: how someone feels, which often lasts.
/// Never measurements, tests, sex, medicine or notes, which are about one day.
const List<String> sameAsYesterdayFields = [
  'flow',
  'mood',
  'symptomsBody',
  'symptomsDigestion',
  'symptomsSkin',
  'symptomsRest',
  'painLevel',
  'painLocation',
  'discharge',
  'energy',
];

/// The values yesterday recorded that today has not, by field.
Map<LogField, Object> sameAsYesterday(
  DailyLog? yesterday,
  DailyLog today, {
  bool includePrivate = true,
}) => {
  if (yesterday != null)
    for (final id in sameAsYesterdayFields)
      if (includePrivate || !privateLogGroups.contains(logGroupOf(id)!.id))
        if (LoggingCatalog.field(id) case final field?)
          if (!field.binding.isLogged(today))
            // "No bleeding" yesterday says nothing about today.
            if (field.binding.read(yesterday) case final value?
                when value != FlowIntensity.none)
              field: value,
};

// ── Search ───────────────────────────────────────────────────────────────────

/// Words people type for things the catalogue calls something else.
const Map<String, List<String>> _synonyms = {
  'flow': ['period', 'bleeding', 'blood', 'menstruation'],
  'painLevel': ['ache', 'hurt', 'sore'],
  'temperatureCelsius': ['bbt', 'basal', 'fever', 'temp'],
  'sleepHours': ['slept', 'nap'],
  'waterMl': ['drink', 'hydration'],
  'exerciseMinutes': ['workout', 'gym', 'sport'],
  'exerciseType': ['workout', 'gym', 'sport'],
  'intimacy': ['sex'],
  'protection': ['contraception', 'birth control'],
  'libido': ['sex drive'],
  'ovulationTest': ['lh', 'opk'],
  'pregnancyTest': ['hcg'],
  'medicineTaken': ['pill', 'painkiller', 'ibuprofen', 'tablet', 'hrt'],
  'notes': ['notes', 'journal', 'diary', 'write'],
  'customTags': ['tag', 'own'],
  'cervicalMucus': ['cm', 'fluid'],
  'symptomsDigestion|Digestive changes': ['poo', 'bowel', 'gas', 'ibs'],
  'symptomsDigestion|Flatulence': ['gas', 'wind'],
  'symptomsDigestion|Diarrhea': ['diarrhoea', 'poo'],
  'symptomsDigestion|Nausea': ['sick', 'vomit'],
  'symptomsSkin|Acne': ['spots', 'pimples', 'breakout'],
  'symptomsRest|Hot flashes': ['hot flushes', 'menopause'],
  'symptomsRest|Fatigue': ['tired', 'exhausted'],
  'symptomsBody|Tender breasts': ['sore boobs', 'breast pain'],
  'symptomsBody|Cramps': ['period pain'],
};

/// Something a search found: one option, or a whole field when [option] is
/// null.
class LogSearchHit {
  const LogSearchHit(this.group, this.field, [this.option]);
  final LogGroup group;
  final LogField field;
  final LogOption? option;

  LogPick? get pick => option == null ? null : LogPick(field, option!);
}

/// Finds options and fields by name, best match first. Scale steps are found
/// as their field: nobody searches for "7".
List<LogSearchHit> searchLogCatalogue(
  String query, {
  Set<String> withoutGroups = const {},
  int limit = 40,
}) {
  final words = query.toLowerCase().trim();
  if (words.isEmpty) return const [];

  int? score(String label, List<String> also) {
    final text = label.toLowerCase();
    if (text.startsWith(words)) return 0;
    if (text.split(RegExp(r'[\s-]')).any((w) => w.startsWith(words))) return 1;
    if (also.any((w) => w.startsWith(words))) return 2;
    if (words.length > 2 && text.contains(words)) return 3;
    return null;
  }

  final hits = <(int, LogSearchHit)>[];
  for (final group in LoggingCatalog.groups) {
    if (withoutGroups.contains(group.id)) continue;
    for (final field in group.fields) {
      final own = score(field.label, _synonyms[field.id] ?? const []);
      if (own != null) hits.add((own, LogSearchHit(group, field)));
      if (field.kind == LogFieldKind.scale) continue;
      for (final option in field.options) {
        final found = score(
          option.label,
          _synonyms['${field.id}|${option.label}'] ?? const [],
        );
        if (found != null) {
          hits.add((found, LogSearchHit(group, field, option)));
        }
      }
    }
  }
  final order = {for (final (i, hit) in hits.indexed) hit.$2: i};
  hits.sort((a, b) {
    final byScore = a.$1.compareTo(b.$1);
    return byScore != 0 ? byScore : order[a.$2]!.compareTo(order[b.$2]!);
  });
  return [for (final hit in hits.take(limit)) hit.$2];
}
