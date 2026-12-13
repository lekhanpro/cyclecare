import '../../../core/utils/date_helpers.dart';
import '../../tracking/domain/cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Journal query
//
// A searchable timeline over daily logs and recorded periods. Pure Dart.
//
// Build a [JournalIndex] once per data change (it folds every searchable
// field up front), then call [JournalIndex.query] per keystroke — the query
// itself is only substring checks over prepared text.
//
// Private observations (intimacy, protection, libido, test results, test
// note) live in a separate haystack that is consulted only when
// [JournalFilter.includePrivate] is true.
// ─────────────────────────────────────────────────────────────────────────────

/// Which field a search term matched, for "matched in …" hints.
enum JournalField {
  notes('Notes'),
  symptoms('Symptoms'),
  customTags('Tags'),
  mood('Mood'),
  medicine('Medicine'),
  periodNotes('Period notes'),
  periodSymptoms('Period symptoms'),

  /// Only reported when private search is opted in.
  privateObservations('Private observations');

  const JournalField(this.label);
  final String label;
}

/// Mood labels for [log], in the order recorded, without blanks or repeats.
///
/// Reads `DailyLog.moods`, which also covers older records holding only the
/// single `mood` value.
List<String> journalMoodLabels(DailyLog log) {
  final labels = <String>[];
  for (final value in log.moods) {
    if (value.trim().isNotEmpty && !labels.contains(value)) labels.add(value);
  }
  return labels;
}

/// One day on the timeline: a daily log, a recorded period start, or both.
class JournalEntry {
  JournalEntry._({
    required this.date,
    required this.log,
    required this.period,
    required this.isPeriodStart,
    required this.symptoms,
    required this.customTags,
    required this.moods,
    required Map<JournalField, String> haystacks,
    required String privateHaystack,
  }) : _haystacks = haystacks,
       _privateHaystack = privateHaystack;

  final DateTime date;

  /// The day's log, or null for a period start with no log.
  final DailyLog? log;

  /// The recorded period covering [date], if any.
  final CycleEvent? period;

  /// True when a recorded period starts on [date].
  final bool isPeriodStart;

  /// Logged symptoms that are not custom tags.
  final List<String> symptoms;

  /// Logged labels that match the person's custom tags.
  final List<String> customTags;

  /// Mood labels (see [journalMoodLabels]).
  final List<String> moods;

  final Map<JournalField, String> _haystacks;
  final String _privateHaystack;

  /// Inside a recorded period, or bleeding (any flow other than none) logged.
  bool get isPeriodDay =>
      period != null || (log?.flow != null && log!.flow != FlowIntensity.none);

  /// The log's notes, or the period's notes on its start day.
  bool get hasNotes =>
      (log?.notes.trim().isNotEmpty ?? false) ||
      (isPeriodStart && (period?.notes.trim().isNotEmpty ?? false));

  bool get hasSymptoms =>
      symptoms.isNotEmpty ||
      customTags.isNotEmpty ||
      (isPeriodStart && (period?.symptoms.isNotEmpty ?? false));

  /// Fields containing [term] (already folded).
  Set<JournalField> _fieldsMatching(String term, bool includePrivate) {
    final found = <JournalField>{
      for (final entry in _haystacks.entries)
        if (entry.value.contains(term)) entry.key,
    };
    if (includePrivate && _privateHaystack.contains(term)) {
      found.add(JournalField.privateObservations);
    }
    return found;
  }
}

/// A search result with the fields that matched.
class JournalMatch {
  const JournalMatch(this.entry, this.matchedFields);
  final JournalEntry entry;

  /// Empty when there was no search text.
  final Set<JournalField> matchedFields;
}

/// Search text and filters. All filters combine with AND.
class JournalFilter {
  const JournalFilter({
    this.text = '',
    this.hasNotes = false,
    this.periodDays = false,
    this.withSymptoms = false,
    this.from,
    this.to,
    this.includePrivate = false,
  });

  /// Whitespace-separated terms; every term must match some field.
  /// Case- and diacritic-insensitive.
  final String text;
  final bool hasNotes;
  final bool periodDays;
  final bool withSymptoms;

  /// Inclusive date bounds; time of day is ignored.
  final DateTime? from;
  final DateTime? to;

  /// Search private observations too. Off by default.
  final bool includePrivate;

  bool get isEmpty =>
      text.trim().isEmpty &&
      !hasNotes &&
      !periodDays &&
      !withSymptoms &&
      from == null &&
      to == null;

  JournalFilter copyWith({
    String? text,
    bool? hasNotes,
    bool? periodDays,
    bool? withSymptoms,
    Object? from = _keep,
    Object? to = _keep,
    bool? includePrivate,
  }) => JournalFilter(
    text: text ?? this.text,
    hasNotes: hasNotes ?? this.hasNotes,
    periodDays: periodDays ?? this.periodDays,
    withSymptoms: withSymptoms ?? this.withSymptoms,
    from: identical(from, _keep) ? this.from : from as DateTime?,
    to: identical(to, _keep) ? this.to : to as DateTime?,
    includePrivate: includePrivate ?? this.includePrivate,
  );

  static const Object _keep = Object();
}

/// Entries of one calendar month, newest first.
class JournalMonth {
  const JournalMonth(this.month, this.matches);

  /// First day of the month.
  final DateTime month;
  final List<JournalMatch> matches;
}

class JournalIndex {
  JournalIndex._(this.entries);

  /// Builds the timeline: one entry per date with a log or a recorded period
  /// start, newest first. [customTags] marks which symptom labels are the
  /// person's own tags (matched case-insensitively).
  factory JournalIndex.build({
    required List<DailyLog> logs,
    List<CycleEvent> periods = const [],
    Iterable<String> customTags = const [],
  }) {
    final tagKeys = {for (final tag in customTags) tag.trim().toLowerCase()};
    final logsByDay = <DateTime, DailyLog>{};
    for (final log in logs) {
      // Saving replaces a day's log, so at most one is expected; keep the
      // first if a restored file holds duplicates.
      logsByDay.putIfAbsent(dateOnly(log.date), () => log);
    }
    final startsByDay = <DateTime, CycleEvent>{};
    for (final period in periods) {
      startsByDay.putIfAbsent(dateOnly(period.startDate), () => period);
    }
    final sortedPeriods = [...periods]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    CycleEvent? periodCovering(DateTime day) {
      for (final period in sortedPeriods) {
        final start = dateOnly(period.startDate);
        if (start.isAfter(day)) continue;
        final end = dateOnly(period.endDate ?? period.startDate);
        if (!day.isAfter(end)) return period;
      }
      return null;
    }

    final days = {...logsByDay.keys, ...startsByDay.keys}.toList()
      ..sort((a, b) => b.compareTo(a));
    final entries = <JournalEntry>[];
    for (final day in days) {
      final log = logsByDay[day];
      final start = startsByDay[day];
      final period = start ?? periodCovering(day);
      final symptoms = <String>[];
      final tags = <String>[];
      for (final label in log?.symptoms ?? const <String>[]) {
        (tagKeys.contains(label.trim().toLowerCase()) ? tags : symptoms).add(
          label,
        );
      }
      final moods = log == null ? const <String>[] : journalMoodLabels(log);
      final haystacks = <JournalField, String>{
        if (log != null && log.notes.trim().isNotEmpty)
          JournalField.notes: foldForSearch(log.notes),
        if (symptoms.isNotEmpty)
          JournalField.symptoms: foldForSearch(symptoms.join('\n')),
        if (tags.isNotEmpty)
          JournalField.customTags: foldForSearch(tags.join('\n')),
        if (moods.isNotEmpty)
          JournalField.mood: foldForSearch(moods.join('\n')),
        if (log?.medicineName?.trim().isNotEmpty ?? false)
          JournalField.medicine: foldForSearch(log!.medicineName!),
        if (start != null && start.notes.trim().isNotEmpty)
          JournalField.periodNotes: foldForSearch(start.notes),
        if (start != null && start.symptoms.isNotEmpty)
          JournalField.periodSymptoms: foldForSearch(start.symptoms.join('\n')),
      };
      final private = log == null
          ? ''
          : foldForSearch(
              [
                log.intimacy,
                log.protection,
                log.libido,
                log.pregnancyTest,
                log.ovulationTest,
                log.testNote,
              ].whereType<String>().join('\n'),
            );
      entries.add(
        JournalEntry._(
          date: day,
          log: log,
          period: period,
          isPeriodStart: start != null,
          symptoms: List.unmodifiable(symptoms),
          customTags: List.unmodifiable(tags),
          moods: List.unmodifiable(moods),
          haystacks: haystacks,
          privateHaystack: private,
        ),
      );
    }
    return JournalIndex._(List.unmodifiable(entries));
  }

  /// Every entry, newest first.
  final List<JournalEntry> entries;

  /// Entries passing [filter], newest first.
  List<JournalMatch> query(JournalFilter filter) {
    final terms = foldForSearch(
      filter.text,
    ).split(RegExp(r'\s+')).where((term) => term.isNotEmpty).toList();
    final from = filter.from == null ? null : dateOnly(filter.from!);
    final to = filter.to == null ? null : dateOnly(filter.to!);
    final results = <JournalMatch>[];
    for (final entry in entries) {
      if (from != null && entry.date.isBefore(from)) continue;
      if (to != null && entry.date.isAfter(to)) continue;
      if (filter.hasNotes && !entry.hasNotes) continue;
      if (filter.periodDays && !entry.isPeriodDay) continue;
      if (filter.withSymptoms && !entry.hasSymptoms) continue;
      final matched = <JournalField>{};
      var all = true;
      for (final term in terms) {
        final fields = entry._fieldsMatching(term, filter.includePrivate);
        if (fields.isEmpty) {
          all = false;
          break;
        }
        matched.addAll(fields);
      }
      if (!all) continue;
      results.add(JournalMatch(entry, Set.unmodifiable(matched)));
    }
    return results;
  }
}

/// Groups [matches] (newest first) by calendar month, newest month first.
List<JournalMonth> groupJournalByMonth(List<JournalMatch> matches) {
  final months = <JournalMonth>[];
  DateTime? current;
  var bucket = <JournalMatch>[];
  for (final match in matches) {
    final month = DateTime(match.entry.date.year, match.entry.date.month);
    if (current != month) {
      if (current != null)
        months.add(JournalMonth(current, List.unmodifiable(bucket)));
      current = month;
      bucket = <JournalMatch>[];
    }
    bucket.add(match);
  }
  if (current != null)
    months.add(JournalMonth(current, List.unmodifiable(bucket)));
  return months;
}

// ── Folding ──────────────────────────────────────────────────────────────────

/// Lower-cases [input] and removes diacritics, so "Café" and "cafe" match.
///
/// Dart has no Unicode normalisation, so precomposed Latin letters are mapped
/// through a table and combining marks (U+0300–U+036F, the decomposed form)
/// are dropped.
String foldForSearch(String input) {
  final lower = input.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    if (rune >= 0x0300 && rune <= 0x036F) continue;
    final char = String.fromCharCode(rune);
    out.write(_foldTable[char] ?? char);
  }
  return out.toString();
}

final Map<String, String> _foldTable = () {
  const groups = <String, String>{
    'a': 'àáâãäåāăąǎ',
    'c': 'çćĉċč',
    'd': 'ďđ',
    'e': 'èéêëēĕėęě',
    'g': 'ĝğġģ',
    'h': 'ĥħ',
    'i': 'ìíîïĩīĭįıǐ',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ñńņňŉ',
    'o': 'òóôõöøōŏőǒ',
    'r': 'ŕŗř',
    's': 'śŝşšș',
    't': 'ţťŧț',
    'u': 'ùúûüũūŭůűųǔ',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżž',
  };
  final table = <String, String>{
    'ß': 'ss',
    'æ': 'ae',
    'œ': 'oe',
    'þ': 'th',
    'ð': 'd',
  };
  groups.forEach((base, variants) {
    for (final rune in variants.runes) {
      table[String.fromCharCode(rune)] = base;
    }
  });
  return table;
}();
