import '../../../core/utils/calendar_day.dart';
import '../../health/domain/urgent_advice.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/log_edit.dart';
import '../../tracking/domain/logging_catalog.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import 'quick_words_lexicon.dart';

// ─────────────────────────────────────────────────────────────────────────────
// "Tell CycleCare": a sentence in, catalogue entries out
//
// Pure Dart, on the phone, the same words always give the same result. It
// never guesses: a word it does not know is handed back as "not understood",
// an amount it cannot be sure of is not recorded, and "no headache" records
// nothing at all.
//
// The steps, in order, over the words of the whole text:
//   1. The day ("yesterday", "2 days ago", "on Monday").
//   2. Phrases of two words or more, longest first, left to right.
//   3. Numbers with their units and what they are about.
//   4. Flow: a flow word and an amount in the same part of the sentence.
//   5. Single words.
//   6. Strength words next to a symptom ("bad cramps").
//   7. Negation in the same part of the sentence ("no headache").
//   8. Clashes, private sections and urgent words.
// A part of the sentence ends at a comma, full stop, "and", "but" and similar.
// ─────────────────────────────────────────────────────────────────────────────

/// One thing the text says to record.
class QuickEntry {
  const QuickEntry({
    required this.field,
    required this.label,
    required this.words,
    this.option,
    this.value,
    this.level,
    this.detail,
    this.corrected = false,
  });

  final LogField field;

  /// The option label, or the value written out for numbers and names.
  final String label;

  /// The words of the text it came from, as typed (lower case).
  final String words;

  /// The catalogue option, for choices.
  final LogOption? option;

  /// The value written to [field] for numbers and medicine names.
  final Object? value;

  /// How strong a symptom was, 1 to 3, when the words said.
  final int? level;

  /// How a converted amount was read, such as "6 glasses at 250 ml".
  final String? detail;

  /// True when a misspelling one letter away was read as [label].
  final bool corrected;

  /// The same choice, whatever the words: field and option or value.
  String get id => '${field.id}|${option?.label ?? ''}';

  bool get isPrivate =>
      privateLogGroups.contains(logGroupOf(field.id)?.id ?? '');

  /// For tests and logs: "symptomsBody|Cramps:3", "sleepHours=6.0".
  String get describe {
    if (option != null) {
      return '${field.id}|${option!.label}${level == null ? '' : ':$level'}';
    }
    return '${field.id}=$value';
  }

  QuickEntry withLevel(int? level) => QuickEntry(
    field: field,
    label: label,
    words: words,
    option: option,
    value: value,
    level: level,
    detail: detail,
    corrected: corrected,
  );

  /// The edits that record this entry on top of [latest], the day as stored
  /// at the moment of saving.
  List<LogEdit> editsOn(DailyLog latest) {
    if (field.id == 'medicineName') {
      final taken = LoggingCatalog.field('medicineTaken')!;
      final name = value! as String;
      final stored = latest.medicineName?.trim() ?? '';
      final already = stored.toLowerCase().contains(name.toLowerCase());
      return [
        LogEdit.set(taken, true),
        if (!already)
          LogEdit.set(field, stored.isEmpty ? name : '$stored, $name'),
      ];
    }
    if (field.id == 'medicineDose') {
      // Never replaces what was written about a dose already.
      final stored = latest.medicineDose?.trim() ?? '';
      return [if (stored.isEmpty) LogEdit.set(field, value)];
    }
    final option = this.option;
    if (option == null) return [LogEdit.set(field, value)];
    if (field.kind == LogFieldKind.multi) {
      return [
        LogEdit.toggle(field, option.value as String, on: true),
        if (level != null) LogEdit.level(field, option.value as String, level),
      ];
    }
    return [LogEdit.set(field, option.value)];
  }
}

/// Words that could not be turned into an entry.
class QuickUnknown {
  const QuickUnknown(this.words, [this.reason]);
  final String words;

  /// Why, when there is more to say than "not understood".
  final String? reason;

  @override
  String toString() => reason == null ? words : '$words ($reason)';
}

class QuickWordsResult {
  const QuickWordsResult({
    required this.day,
    this.dayWords,
    this.dayProblem,
    this.entries = const [],
    this.unknown = const [],
    this.leftOut = const [],
    this.hiddenPrivate = 0,
    this.urgent,
  });

  /// The day the entries are for.
  final DateTime day;

  /// The words that set [day], such as "yesterday". Null when it is today or
  /// the day the text was written for.
  final String? dayWords;

  /// Set when the day cannot be used: in the future, or two days named.
  final String? dayProblem;

  final List<QuickEntry> entries;
  final List<QuickUnknown> unknown;

  /// What the text said did not happen ("no headache"). Nothing is recorded
  /// for these.
  final List<String> leftOut;

  /// Entries of private sections left out while they are hidden.
  final int hiddenPrivate;

  /// Advice to show first, when the words or the entries call for it.
  final UrgentAdvice? urgent;

  bool get canSave => entries.isNotEmpty && dayProblem == null;
  bool get isEmpty =>
      entries.isEmpty && unknown.isEmpty && leftOut.isEmpty && urgent == null;

  /// The day with every entry recorded on [base].
  DailyLog applyTo(DailyLog base) {
    var log = base;
    for (final entry in entries) {
      for (final edit in entry.editsOn(log)) {
        log = edit.apply(log);
      }
    }
    return log;
  }
}

/// Reads [text]. [today] is the calendar day it is now, and what "yesterday"
/// counts from. [from] is the day the entries are for when the text names none:
/// [today] unless given. Private sections are left out when [hidePrivate] is on;
/// [pregnant] only changes which urgent advice is shown.
QuickWordsResult parseQuickWords(
  String text, {
  required DateTime today,
  DateTime? from,
  bool hidePrivate = false,
  bool pregnant = false,
}) {
  final day0 = calendarDay(today);
  if (text.length > 2000) text = text.substring(0, 2000);
  final parser = _Parser(_tokenize(text), day0);
  parser.run();

  // ── The day ──
  DateTime day = calendarDay(from ?? day0);
  String? dayProblem;
  final offsets = parser.dayOffsets.values.toSet();
  if (offsets.length > 1) {
    dayProblem = 'Two days are named. Say one day at a time.';
  } else if (offsets.isNotEmpty) {
    final offset = offsets.single;
    if (offset > 0) {
      dayProblem = 'Only today or an earlier day can be recorded.';
    } else {
      day = addCalendarDays(day0, offset);
    }
  }
  final dayWords = offsets.length == 1 && offsets.single != 0
      ? parser.dayOffsets.keys.first
      : null;

  // ── Clashes ──
  final unknown = [...parser.unknown];
  var entries = <QuickEntry>[];
  for (final entry in parser.entries) {
    final same = entries.indexWhere((e) => e.id == entry.id);
    if (same >= 0) {
      final kept = entries[same];
      if (entry.option == null && entry.value != kept.value) {
        unknown.add(
          QuickUnknown(
            '${kept.words}, ${entry.words}',
            'Two answers for ${_fieldName(entry.field)}',
          ),
        );
        entries.removeAt(same);
      } else if ((entry.level ?? 0) > (kept.level ?? 0)) {
        entries[same] = kept.withLevel(entry.level);
      }
      continue;
    }
    entries.add(entry);
  }
  // A choice of one: two different answers are not a guess we make.
  final single = <String, List<QuickEntry>>{};
  for (final entry in entries) {
    if (entry.field.kind == LogFieldKind.single &&
        entry.field.id != 'medicineTaken') {
      single.putIfAbsent(entry.field.id, () => []).add(entry);
    }
  }
  for (final clash in single.values.where((list) => list.length > 1)) {
    entries.removeWhere(clash.contains);
    unknown.add(
      QuickUnknown(
        clash.map((e) => e.words).join(', '),
        'Two answers for ${_fieldName(clash.first.field)}',
      ),
    );
  }
  if (entries.any((e) => e.field.id == 'medicineName')) {
    entries.removeWhere((e) => e.field.id == 'medicineTaken');
  }
  final moods = entries.where((e) => e.field.id == 'mood').toList();
  if (moods.length > DailyLog.maxMoods) {
    final extra = moods.skip(DailyLog.maxMoods).toList();
    entries.removeWhere(extra.contains);
    unknown.add(
      QuickUnknown(
        extra.map((e) => e.words).join(', '),
        'A day holds up to ${DailyLog.maxMoods} moods',
      ),
    );
  }
  var hidden = 0;
  if (hidePrivate) {
    hidden = entries.where((e) => e.isPrivate).length;
    entries = [
      for (final e in entries)
        if (!e.isPrivate) e,
    ];
  }

  // ── Urgent ──
  final log = QuickWordsResult(
    day: day,
    entries: entries,
  ).applyTo(DailyLog(date: day));
  final urgent =
      urgentAdviceForText(text) ??
      (_fainting.hasMatch(text.toLowerCase())
          ? urgentAdvice(UrgentReason.breathingOrChest)
          : null) ??
      urgentAdviceFor(log, pregnant: pregnant);

  return QuickWordsResult(
    day: day,
    dayWords: dayWords,
    dayProblem: dayProblem,
    entries: List.unmodifiable(entries),
    unknown: List.unmodifiable(unknown),
    leftOut: List.unmodifiable(parser.leftOut),
    hiddenPrivate: hidden,
    urgent: urgent,
  );
}

/// Fainting and blacking out. The shared rules know "fainted" and "passed
/// out"; these are the other ways people say it. Source for treating it as
/// an emergency: NHS, "Fainting" (call 999 if someone does not wake up
/// within a minute, or faints with chest pain or a racing heart) and the
/// heavy bleeding advice in urgent_advice.dart.
final _fainting = RegExp(
  r'\bfaint(ing|ed|s)?\b|\bblack(ed|ing)? out\b|\bcollaps(e|ed|ing)\b|'
  r'\blost consciousness\b|\bpass(ing)? out\b',
);

/// Pain words a number can be about, used up with it. Symptom words such as
/// "cramps" stay, to be recorded as well.
const _painContext = {'pain', 'pains', 'painlevel', 'level', 'score'};

String _fieldName(LogField field) => switch (field.id) {
  'flow' => 'flow',
  'energy' => 'energy',
  'sleepQuality' => 'sleep',
  'sleepHours' => 'sleep',
  'waterMl' => 'water',
  'temperatureCelsius' => 'temperature',
  'weightKg' => 'weight',
  'painLevel' => 'pain',
  'exerciseMinutes' => 'time moving',
  _ => field.label.toLowerCase(),
};

// ── Words ───────────────────────────────────────────────────────────────────

enum _Kind { word, number, stop }

class _Token {
  _Token(this.text, this.kind, [this.number]);
  final String text;
  final _Kind kind;
  double? number;

  /// Index of the part of the sentence.
  int clause = 0;
  bool used = false;

  /// The word with a plural ending taken off, and the word itself.
  late final Set<String> forms = _forms(text);
}

Set<String> _forms(String w) {
  final forms = {w};
  if (w.length >= 4 &&
      w.endsWith('s') &&
      !w.endsWith('ss') &&
      !w.endsWith('us') &&
      !w.endsWith('is')) {
    forms.add(w.substring(0, w.length - 1));
    if (w.endsWith('es')) forms.add(w.substring(0, w.length - 2));
    if (w.endsWith('ies') && w.length > 4) {
      forms.add('${w.substring(0, w.length - 3)}y');
    }
  }
  return forms;
}

bool _sameWord(_Token token, String key) =>
    token.kind != _Kind.stop &&
    (token.forms.contains(key) || _forms(key).contains(token.text));

const _wordNumbers = {
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

/// Words that end a part of the sentence.
const _clauseWords = {
  'and',
  'but',
  'also',
  'plus',
  'then',
  'though',
  'although',
  'while',
  'whereas',
};

/// Units after which "a" or "an" means one.
const _countUnits = {
  'hour',
  'hr',
  'glass',
  'cup',
  'litre',
  'liter',
  'bottle',
  'day',
  'week',
};

final _tokenPattern = RegExp(r'\d+(?:\.\d+)?|[a-z][a-z0-9]*|[,;!?\n/&+.:()]');

List<_Token> _tokenize(String input) {
  var text = input
      .toLowerCase()
      .replaceAll(RegExp('[’‘`´]'), "'")
      .replaceAllMapped(RegExp(r"\b(i)'m\b"), (_) => 'i am')
      .replaceAllMapped(RegExp(r"\bi'll\b"), (_) => 'i will')
      .replaceAllMapped(RegExp(r"\bi've\b"), (_) => 'i have')
      .replaceAllMapped(RegExp(r"\bi'd\b"), (_) => 'i would')
      .replaceAll(RegExp(r'\bim\b'), 'i am')
      .replaceAll("'", '')
      .replaceAll('°', ' degree ')
      .replaceAll('½', '.5')
      // "-" joins words ("egg-white", "light-headed") and is never a minus.
      .replaceAll('-', ' ');
  // "36,6" is a decimal comma; "6,7" stays two numbers.
  text = text.replaceAllMapped(
    RegExp(r'\b(3\d|4[0-3]|9\d|10\d),(\d{1,2})\b'),
    (m) => '${m[1]}.${m[2]}',
  );

  final raw = [for (final m in _tokenPattern.allMatches(text)) m[0]!];
  final tokens = <_Token>[];
  for (var i = 0; i < raw.length; i++) {
    final word = raw[i];
    final next = i + 1 < raw.length ? raw[i + 1] : '';
    final value = double.tryParse(word) ?? _wordNumbers[word]?.toDouble();
    if (value != null) {
      var number = value;
      // "twenty five"
      if (value >= 20 && value % 10 == 0 && (_wordNumbers[next] ?? 10) < 10) {
        number += _wordNumbers[next]!;
        i++;
      }
      // "six and a half"
      if (i + 3 < raw.length + 0 &&
          raw.length > i + 3 &&
          raw[i + 1] == 'and' &&
          raw[i + 2] == 'a' &&
          raw[i + 3] == 'half') {
        number += 0.5;
        i += 3;
      }
      tokens.add(_Token(word, _Kind.number, number));
      continue;
    }
    // "half an hour", "half a litre"
    if (word == 'half' && (next == 'an' || next == 'a')) {
      tokens.add(_Token('half', _Kind.number, 0.5));
      i++;
      continue;
    }
    // "an hour", "a glass of water"
    if ((word == 'a' || word == 'an') &&
        _forms(next).any(_countUnits.contains)) {
      tokens.add(_Token(word, _Kind.number, 1));
      continue;
    }
    if (word.length == 1 && ',;!?\n/&+.:()'.contains(word)) {
      tokens.add(_Token(word, _Kind.stop));
      continue;
    }
    tokens.add(_Token(word, _Kind.word));
  }
  var clause = 0;
  for (final token in tokens) {
    final ends =
        (token.kind == _Kind.stop && token.text != '/') ||
        _clauseWords.contains(token.text);
    if (ends) clause++;
    token.clause = clause;
    if (ends) clause++;
  }
  return tokens;
}

// ── Phrases ─────────────────────────────────────────────────────────────────

class _Phrase {
  _Phrase(this.words, this.field, this.label);
  final List<String> words;
  final String field;
  final String label;
}

/// Every phrase, longest first. Built once.
final List<_Phrase> _phrases = () {
  final seen = <String>{};
  final out = <_Phrase>[];
  void add(String phrase, String field, String label) {
    final words = [
      for (final m in _tokenPattern.allMatches(
        phrase.toLowerCase().replaceAll('-', ' ').replaceAll("'", ''),
      ))
        m[0]!,
    ];
    final key = words.join(' ');
    if (words.isEmpty || !seen.add(key)) return;
    out.add(_Phrase(words, field, label));
  }

  for (final MapEntry(key: (field, label), value: phrases)
      in quickPhrases.entries) {
    for (final phrase in phrases) {
      add(phrase, field, label);
    }
  }
  for (final MapEntry(key: name, value: phrases) in quickMedicines.entries) {
    for (final phrase in phrases) {
      add(phrase, 'medicineName', name);
    }
  }
  for (final phrase in quickMedicineWords) {
    add(phrase, 'medicineTaken', 'Taken');
  }
  // The catalogue's own words, where a word means one thing.
  const ownWords = [
    'mood',
    'symptomsBody',
    'symptomsDigestion',
    'symptomsSkin',
    'symptomsRest',
    'exerciseType',
    'careActions',
    'sleepQuality',
  ];
  const notOwn = {
    'Bleeding',
    'Spotting',
    'Other',
    'Strength',
    'Low energy',
    'Normal',
    'Weird',
    'Hunger',
    'Sickness',
    'Ill',
    'Tension',
  };
  for (final id in ownWords) {
    for (final option in LoggingCatalog.field(id)!.options) {
      if (!notOwn.contains(option.label)) add(option.label, id, option.label);
    }
  }
  // "Tension" is how stress is often said in Indian English; the catalogue
  // has it as a mood of its own, so it is recorded as said.
  add('tension', 'mood', 'Tension');
  add('tensed', 'mood', 'Tension');
  add('weird', 'mood', 'Weird');
  out.sort((a, b) => b.words.length.compareTo(a.words.length));
  return out;
}();

final Map<String, List<_Phrase>> _byFirstWord = () {
  final map = <String, List<_Phrase>>{};
  for (final phrase in _phrases) {
    for (final form in _forms(phrase.words.first)) {
      map.putIfAbsent(form, () => []).add(phrase);
    }
  }
  return map;
}();

final List<_Phrase> _singleWords = _phrases
    .where((p) => p.words.length == 1)
    .toList();

LogOption? _optionOf(LogField field, String label) {
  for (final option in field.options) {
    if (option.label == label) return option;
  }
  return null;
}

class _Parser {
  _Parser(this.tokens, this.today);

  final List<_Token> tokens;
  final DateTime today;
  final entries = <QuickEntry>[];
  final unknown = <QuickUnknown>[];
  final leftOut = <String>[];

  /// Day words to the day they name, counted from today.
  final dayOffsets = <String, int>{};

  /// Where each entry's words are, by entry.
  final _spans = <QuickEntry, (int, int)>{};

  void run() {
    _days();
    _phrasesOf(minWords: 2);
    _phrasesOf(minWords: 1, only: const {'medicineName', 'medicineTaken'});
    _numbers();
    _flow();
    _phrasesOf(minWords: 1);
    _typos();
    _strength();
    _negation();
    _leftovers();
    // In the order they were said.
    entries.sort((a, b) => _spans[a]!.$1.compareTo(_spans[b]!.$1));
  }

  String _words(int from, int to) => tokens
      .sublist(from, to)
      .where((t) => t.kind != _Kind.stop)
      .map((t) => t.text)
      .join(' ');

  void _record(
    String fieldId,
    String label,
    int from,
    int to, {
    Object? value,
    String? detail,
    bool corrected = false,
  }) {
    final field = LoggingCatalog.field(fieldId)!;
    final option = value == null ? _optionOf(field, label) : null;
    final entry = QuickEntry(
      field: field,
      label: label,
      words: _words(from, to),
      option: option,
      value: value ?? (fieldId == 'medicineName' ? label : null),
      detail: detail,
      corrected: corrected,
    );
    for (var i = from; i < to; i++) {
      tokens[i].used = true;
    }
    entries.add(entry);
    _spans[entry] = (from, to);
  }

  // 1. The day.
  void _days() {
    const weekdays = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    bool at(int i, String word) =>
        i >= 0 && i < tokens.length && tokens[i].text == word;
    void use(int from, int to) {
      for (var i = from; i < to; i++) {
        tokens[i].used = true;
      }
    }

    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.used) continue;
      // "since yesterday" says how long, not which day.
      if ((at(i, 'yesterday') || at(i, 'morning') || at(i, 'last')) &&
          (at(i - 1, 'since') || at(i - 1, 'from') || at(i - 1, 'than'))) {
        use(i - 1, at(i, 'last') ? i + 2 : i + 1);
        continue;
      }
      if (at(i, 'day') && at(i + 1, 'before') && at(i + 2, 'yesterday')) {
        dayOffsets['day before yesterday'] = -2;
        use(i, i + 3);
      } else if (t.text == 'yesterday') {
        dayOffsets['yesterday'] = -1;
        use(i, i + 1);
        if (at(i + 1, 'night') || at(i + 1, 'evening')) use(i + 1, i + 2);
      } else if (t.text == 'today' || t.text == 'tonight') {
        dayOffsets[t.text] = 0;
        use(i, i + 1);
      } else if (t.text == 'tomorrow') {
        dayOffsets['tomorrow'] = 1;
        use(i, i + 1);
      } else if (t.kind == _Kind.number &&
          _forms(tokens.elementAtOrNull(i + 1)?.text ?? '').contains('day') &&
          at(i + 2, 'ago')) {
        final n = t.number!;
        if (n == n.roundToDouble() && n >= 0) {
          dayOffsets['${n.toInt()} days ago'] = -n.toInt();
          use(i, i + 3);
        }
      } else if (at(i, 'last') && at(i + 1, 'night')) {
        // Sleep is recorded on the morning it ends, so "last night" is today.
        use(i, i + 2);
      } else if (weekdays.contains(t.text.replaceAll(RegExp(r's$'), ''))) {
        final name = t.text.replaceAll(RegExp(r's$'), '');
        dayOffsets[name] = _weekdayOffset(weekdays.indexOf(name) + 1);
        use(i, i + 1);
        if (at(i - 1, 'on') || at(i - 1, 'last')) use(i - 1, i);
      }
    }
  }

  int _weekdayOffset(int weekday) {
    // The most recent one, today included.
    final back = (today.weekday - weekday) % 7;
    return -back;
  }

  // 2 and 5. Phrases, left to right, longest first.
  void _phrasesOf({required int minWords, Set<String>? only}) {
    for (var i = 0; i < tokens.length; i++) {
      if (tokens[i].used || tokens[i].kind == _Kind.stop) continue;
      final candidates = minWords == 1
          ? _singleWords.where(
              (p) =>
                  (only == null || only.contains(p.field)) &&
                  _sameWord(tokens[i], p.words.first),
            )
          : {
              for (final form in tokens[i].forms) ...?_byFirstWord[form],
            }.where((p) => p.words.length >= minWords);
      _Phrase? best;
      for (final phrase in candidates) {
        final n = phrase.words.length;
        if (i + n > tokens.length) continue;
        var fits = true;
        for (var j = 0; j < n && fits; j++) {
          final token = tokens[i + j];
          fits = !token.used && _sameWord(token, phrase.words[j]);
        }
        if (fits && (best == null || n > best.words.length)) best = phrase;
      }
      if (best == null) continue;
      _record(best.field, best.label, i, i + best.words.length);
      i += best.words.length - 1;
    }
  }

  // 3. Numbers.
  bool _clauseHas(int clause, Set<String> words) =>
      tokens.any((t) => t.clause == clause && t.forms.any(words.contains));

  void _useContext(int clause, Set<String> words) {
    for (final t in tokens) {
      if (t.clause == clause && !t.used && t.forms.any(words.contains)) {
        t.used = true;
      }
    }
  }

  bool _clauseHasExercise(int clause) =>
      _clauseHas(clause, quickExerciseWords) ||
      entries.any(
        (e) =>
            e.field.id == 'exerciseType' &&
            tokens[_spans[e]!.$1].clause == clause,
      ) ||
      tokens.any(
        (t) =>
            t.clause == clause &&
            _phrases.any(
              (p) =>
                  p.field == 'exerciseType' &&
                  p.words.length == 1 &&
                  _sameWord(t, p.words.first),
            ),
      );

  void _numbers() {
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.used || t.kind != _Kind.number) continue;
      final n = t.number!;
      final clause = t.clause;
      final unit = i + 1 < tokens.length && tokens[i + 1].kind == _Kind.word
          ? tokens[i + 1]
          : null;
      final u = unit?.forms ?? const <String>{};
      bool unitIs(Set<String> names) => u.any(names.contains);
      String num(double v) =>
          v == v.roundToDouble() ? v.toInt().toString() : v.toString();

      void problem(int to, String reason) {
        for (var k = i; k < to; k++) {
          tokens[k].used = true;
        }
        unknown.add(QuickUnknown(_words(i, to), reason));
        // What the number was about is part of the same question.
        for (final words in const [
          quickSleepWords,
          quickWaterWords,
          quickTemperatureWords,
          quickWeightWords,
          _painContext,
        ]) {
          _useContext(clause, words);
        }
      }

      // Pain out of ten.
      final outOfTen =
          (i + 2 < tokens.length &&
              tokens[i + 1].text == '/' &&
              tokens[i + 2].number == 10) ||
          (i + 3 < tokens.length &&
              tokens[i + 1].text == 'out' &&
              tokens[i + 2].text == 'of' &&
              tokens[i + 3].number == 10);
      final painBefore =
          i > 0 &&
          (tokens[i - 1].forms.any(quickPainWords.contains) ||
              ((tokens[i - 1].text == 'level' ||
                      tokens[i - 1].text == 'score' ||
                      tokens[i - 1].text == 'is' ||
                      tokens[i - 1].text == 'was') &&
                  _clauseHas(clause, quickPainWords)));
      if (outOfTen || (painBefore && unit == null)) {
        final end = outOfTen
            ? (tokens[i + 1].text == '/' ? i + 3 : i + 4)
            : i + 1;
        if (!_clauseHas(clause, quickPainWords)) {
          problem(
            end,
            'Say what the number is about, such as pain 6 out of 10',
          );
          continue;
        }
        if (n != n.roundToDouble() || n < 0 || n > 10) {
          problem(end, 'Pain is a whole number from 0 to 10');
          continue;
        }
        _record('painLevel', 'Pain ${num(n)} of 10', i, end, value: n.toInt());
        _useContext(clause, _painContext);
        continue;
      }

      // Hours: sleep or movement.
      if (unitIs({'h', 'hr', 'hrs', 'hour'})) {
        var end = i + 2;
        // "6 hours 30 minutes"
        var hours = n;
        if (end + 1 < tokens.length &&
            tokens[end].kind == _Kind.number &&
            tokens[end + 1].forms.any(
              {'min', 'mins', 'minute', 'm'}.contains,
            )) {
          hours += tokens[end].number! / 60;
          end += 2;
        }
        if (_clauseHas(clause, quickSleepWords)) {
          if (hours > 24) {
            problem(end, 'More than 24 hours of sleep');
            continue;
          }
          final rounded = (hours * 4).round() / 4;
          _record(
            'sleepHours',
            'Slept ${num(rounded)} h',
            i,
            end,
            value: rounded,
          );
          _useContext(clause, quickSleepWords);
          continue;
        }
        if (_clauseHasExercise(clause)) {
          final minutes = (hours * 60).round();
          if (minutes > 1440) {
            problem(end, 'More than a day of movement');
            continue;
          }
          _record(
            'exerciseMinutes',
            '$minutes min moving',
            i,
            end,
            value: minutes,
          );
          _useContext(clause, quickExerciseWords);
          continue;
        }
        problem(end, 'Say what the hours were: sleep or movement');
        continue;
      }

      // Minutes: movement.
      if (unitIs({'min', 'mins', 'minute', 'm'})) {
        if (_clauseHasExercise(clause)) {
          if (n > 1440 || n != n.roundToDouble()) {
            problem(i + 2, 'Minutes moving is a whole number up to 1440');
            continue;
          }
          _record(
            'exerciseMinutes',
            '${n.toInt()} min moving',
            i,
            i + 2,
            value: n.toInt(),
          );
          _useContext(clause, quickExerciseWords);
          continue;
        }
        problem(i + 2, 'Say what the minutes were, such as a 30 minute walk');
        continue;
      }

      // Water.
      const glassWords = {'glass', 'glasse', 'cup', 'cupful'};
      const litreWords = {'l', 'litre', 'liter', 'ltr', 'lt', 'litr'};
      const mlWords = {'ml', 'millilitre', 'milliliter', 'mls'};
      const ozWords = {'oz', 'ounce', 'floz'};
      if (unitIs({...glassWords, ...litreWords, ...mlWords, ...ozWords})) {
        var end = i + 2;
        if (unitIs(ozWords) && n > 0 && unit!.text == 'fl') end++;
        if (!_clauseHas(clause, quickWaterWords)) {
          problem(end, 'Say what it was, such as 2 litres of water');
          continue;
        }
        final (ml, detail) = unitIs(glassWords)
            ? (
                n * 250,
                '${num(n)} ${n == 1 ? unit!.text : '${unit!.text.replaceAll(RegExp(r'(es|s)$'), '')}${unit.text.startsWith('glass') ? 'es' : 's'}'} at 250 ml',
              )
            : unitIs(litreWords)
            ? (n * 1000, '${num(n)} l')
            : unitIs(ozWords)
            ? (n * 29.5735, '${num(n)} US fl oz')
            : (n, null);
        final whole = ml.round();
        if (whole > 10000) {
          problem(end, 'More than 10 litres of water');
          continue;
        }
        _record(
          'waterMl',
          'Water $whole ml',
          i,
          end,
          value: whole,
          detail: detail,
        );
        _useContext(clause, quickWaterWords);
        continue;
      }

      // Temperature.
      const cWords = {'c', 'celsius', 'centigrade', 'celcius'};
      const fWords = {'f', 'fahrenheit', 'farenheit', 'fahrenheight'};
      const degreeWords = {'degree', 'deg'};
      final hasTemp = _clauseHas(clause, quickTemperatureWords);
      if (unitIs({...cWords, ...fWords, ...degreeWords}) ||
          (hasTemp && unit == null) ||
          (hasTemp &&
              i > 0 &&
              tokens[i - 1].forms.any(quickTemperatureWords.contains))) {
        var end = unit != null && unitIs({...cWords, ...fWords, ...degreeWords})
            ? i + 2
            : i + 1;
        var scale = unitIs(cWords)
            ? 'C'
            : unitIs(fWords)
            ? 'F'
            : null;
        if (scale == null && end < tokens.length) {
          final after = tokens[end].forms;
          if (after.any(cWords.contains)) {
            scale = 'C';
            end++;
          } else if (after.any(fWords.contains)) {
            scale = 'F';
            end++;
          }
        }
        // Without a scale the number itself settles it: body temperatures in
        // Celsius and Fahrenheit do not overlap.
        scale ??= n >= 34 && n <= 43
            ? 'C'
            : n >= 93.2 && n <= 109.4
            ? 'F'
            : null;
        final celsius = scale == 'F' ? (n - 32) * 5 / 9 : n;
        if (scale == null || celsius < 34 || celsius > 43) {
          problem(end, 'Not a body temperature this can record');
          continue;
        }
        final value = (celsius * 100).round() / 100;
        _record(
          'temperatureCelsius',
          '${value.toStringAsFixed(2)} °C',
          i,
          end,
          value: value,
          detail: scale == 'F' ? '${num(n)} °F' : null,
        );
        _useContext(clause, quickTemperatureWords);
        continue;
      }

      // Weight.
      const kgWords = {'kg', 'kgs', 'kilo', 'kilogram', 'kilogramme'};
      const lbWords = {'lb', 'lbs', 'pound'};
      const stoneWords = {'st', 'stone'};
      if (unitIs({...kgWords, ...lbWords, ...stoneWords})) {
        var end = i + 2;
        double kg;
        String? detail;
        if (unitIs(stoneWords)) {
          var pounds = n * 14;
          if (end < tokens.length && tokens[end].kind == _Kind.number) {
            pounds += tokens[end].number!;
            end++;
            if (end < tokens.length &&
                tokens[end].forms.any(lbWords.contains)) {
              end++;
            }
          }
          kg = pounds * 0.45359237;
          detail = '${num(n)} st ${num(pounds - n * 14)} lb';
        } else if (unitIs(lbWords)) {
          kg = n * 0.45359237;
          detail = '${num(n)} lb';
        } else {
          kg = n;
        }
        if (kg < 20 || kg > 350) {
          problem(end, 'Not a weight this can record');
          continue;
        }
        final value = (kg * 10).round() / 10;
        _record('weightKg', '$value kg', i, end, value: value, detail: detail);
        _useContext(clause, quickWeightWords);
        continue;
      }

      // A dose, beside a medicine.
      if (unitIs({'mg', 'milligram', 'mcg', 'g'}) &&
          entries.any(
            (e) =>
                e.field.id == 'medicineName' &&
                tokens[_spans[e]!.$1].clause == clause,
          )) {
        _record(
          'medicineDose',
          '${num(n)} ${unit!.text}',
          i,
          i + 2,
          value: '${num(n)} ${unit.text}',
        );
        continue;
      }
      // "Dolo 650" is a name, not an amount.
      if (i > 0 && tokens[i - 1].used && n == 650) {
        t.used = true;
        continue;
      }

      // A number that is clearly about one thing, without a unit.
      if (unit == null || !unitIs({'day', 'week'})) {
        if (_clauseHas(clause, quickSleepWords) &&
            n > 0 &&
            n <= 24 &&
            unit?.text != 'times') {
          final rounded = (n * 4).round() / 4;
          _record(
            'sleepHours',
            'Slept ${num(rounded)} h',
            i,
            i + 1,
            value: rounded,
          );
          _useContext(clause, quickSleepWords);
          continue;
        }
        if (_clauseHas(clause, quickWeightWords)) {
          problem(i + 1, 'Say kg, lb or stone');
          continue;
        }
        if (_clauseHas(clause, quickWaterWords)) {
          problem(i + 1, 'Say ml, litres or glasses');
          continue;
        }
      }
    }
  }

  // 4. Flow.
  void _flow() {
    const amounts = {
      'spotting': 'Spotting',
      'spotted': 'Spotting',
      'spot': 'Spotting',
      'light': 'Light',
      'lightly': 'Light',
      'lite': 'Light',
      'medium': 'Medium',
      'moderate': 'Medium',
      'normal': 'Medium',
      'regular': 'Medium',
      'average': 'Medium',
      'usual': 'Medium',
      'heavy': 'Heavy',
      'heavily': 'Heavy',
      'heavey': 'Heavy',
      'havy': 'Heavy',
      'flooding': 'Very heavy',
      'flooded': 'Very heavy',
    };
    const very = {
      'very',
      'really',
      'extremely',
      'super',
      'so',
      'crazy',
      'insanely',
    };
    final clauses = {for (final t in tokens) t.clause};
    for (final clause in clauses) {
      final here = [
        for (var i = 0; i < tokens.length; i++)
          if (tokens[i].clause == clause && !tokens[i].used) i,
      ];
      final nouns = here
          .where((i) => tokens[i].forms.any(quickFlowNouns.contains))
          .toList();
      final found = here
          .where((i) => amounts.containsKey(tokens[i].text))
          .toList();
      // Spotting and flooding say it on their own.
      final alone = found.where(
        (i) => {
          'spotting',
          'spotted',
          'flooding',
          'flooded',
        }.contains(tokens[i].text),
      );
      if (nouns.isEmpty && alone.isEmpty) continue;
      final usable = nouns.isEmpty ? alone.toList() : found;
      final labels = {
        for (final i in usable)
          (tokens[i].text == 'heavy' || tokens[i].text == 'heavily') &&
                  i > 0 &&
                  very.contains(tokens[i - 1].text)
              ? 'Very heavy'
              : amounts[tokens[i].text]!,
      };
      if (labels.length > 1) {
        for (final i in [...nouns, ...usable]) {
          tokens[i].used = true;
        }
        unknown.add(
          QuickUnknown(
            _words(here.first, here.last + 1),
            'Two answers for flow',
          ),
        );
        continue;
      }
      if (labels.isEmpty) {
        // A flow word without an amount: ask, do not guess. "blood" alone
        // can be about anything, so it is left to the words around it.
        final noun = nouns.firstWhere(
          (i) => tokens[i].text != 'blood',
          orElse: () => -1,
        );
        if (noun < 0) continue;
        tokens[noun].used = true;
        // "No period yet" says something, and records nothing.
        final negated = here.any(
          (i) => i < noun && quickNegations.contains(tokens[i].text),
        );
        if (negated) {
          for (final i in here.where(
            (i) => i < noun && quickNegations.contains(tokens[i].text),
          )) {
            tokens[i].used = true;
          }
          leftOut.add('Bleeding');
          continue;
        }
        unknown.add(
          QuickUnknown(
            _words(noun, noun + 1),
            'Say how heavy: spotting, light, medium or heavy',
          ),
        );
        continue;
      }
      final label = labels.single;
      final used = [...nouns, ...usable];
      for (final i in usable) {
        if (i > 0 && very.contains(tokens[i - 1].text)) used.add(i - 1);
      }
      used.sort();
      _record('flow', label, used.first, used.first + 1);
      for (final i in used) {
        tokens[i].used = true;
      }
      // The entry's words are all of them.
      final entry = entries.removeLast();
      final whole = QuickEntry(
        field: entry.field,
        label: entry.label,
        words: used.map((i) => tokens[i].text).join(' '),
        option: entry.option,
      );
      entries.add(whole);
      _spans[whole] = (used.first, used.last + 1);
    }
  }

  // Misspellings one letter away from a known word, when only one is.
  void _typos() {
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.used || t.kind != _Kind.word || t.text.length < 6) continue;
      if (quickFillers.contains(t.text) ||
          quickStrengthWords.containsKey(t.text) ||
          quickNegations.contains(t.text)) {
        continue;
      }
      final targets = <String, _Phrase>{};
      for (final phrase in _singleWords) {
        final word = phrase.words.single;
        if (word.length < 6) continue;
        if (_oneEditApart(t.text, word)) {
          targets['${phrase.field}|${phrase.label}'] = phrase;
        }
      }
      if (targets.length != 1) continue;
      final phrase = targets.values.single;
      _record(phrase.field, phrase.label, i, i + 1, corrected: true);
    }
  }

  // 6. Strength.
  void _strength() {
    for (final (index, entry) in entries.indexed.toList()) {
      if (entry.field.jsonKey != 'symptoms' ||
          entry.field.kind != LogFieldKind.multi) {
        continue;
      }
      final (from, to) = _spans[entry]!;
      final clause = tokens[from].clause;
      int? found;
      // Before: "really bad cramps", "a bit of a headache".
      for (var i = from - 1; i >= 0 && i >= from - 4; i--) {
        final t = tokens[i];
        if (t.clause != clause || quickNegations.contains(t.text)) break;
        if (t.used && !quickStrengthWords.containsKey(t.text)) break;
        final level = quickStrengthWords[t.text];
        if (level != null && !t.used) {
          found = i;
          break;
        }
      }
      // After: "cramps are really bad".
      if (found == null) {
        for (var i = to; i < tokens.length && i < to + 4; i++) {
          final t = tokens[i];
          if (t.clause != clause ||
              quickNegations.contains(t.text) ||
              (t.used && !quickStrengthWords.containsKey(t.text))) {
            break;
          }
          if (quickStrengthWords.containsKey(t.text) && !t.used) {
            found = i;
            break;
          }
        }
      }
      if (found == null) continue;
      tokens[found].used = true;
      final level = quickStrengthWords[tokens[found].text]!;
      final strong = entry.withLevel(level);
      entries[index] = strong;
      _spans[strong] = _spans[entry]!;
    }
  }

  // 7. Negation.
  void _negation() {
    const after = {'gone', 'stopped', 'away', 'over'};
    // "No pain": pain without a number is nothing to record either way.
    for (var i = 1; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.used || !t.forms.any(_painContext.contains)) continue;
      final negation = tokens
          .sublist(0, i)
          .lastIndexWhere(
            (k) => k.clause == t.clause && quickNegations.contains(k.text),
          );
      if (negation < 0) continue;
      t.used = tokens[negation].used = true;
      leftOut.add('Pain');
    }
    for (final entry in [...entries]) {
      final (from, to) = _spans[entry]!;
      final clause = tokens[from].clause;
      final before = [
        for (var i = 0; i < from; i++)
          if (tokens[i].clause == clause &&
              quickNegations.contains(tokens[i].text))
            i,
      ];
      final later = [
        for (var i = to; i < tokens.length; i++)
          if (tokens[i].clause == clause &&
              !tokens[i].used &&
              after.contains(tokens[i].text))
            i,
      ];
      if (before.isEmpty && later.isEmpty) continue;
      entries.remove(entry);
      leftOut.add(entry.field.id == 'medicineTaken' ? 'Medicine' : entry.label);
      for (final i in [...before, ...later]) {
        tokens[i].used = true;
      }
    }
  }

  // What is left: shown as not understood.
  void _leftovers() {
    const edges = {
      'took',
      'take',
      'got',
      'get',
      'only',
      'used',
      'a',
      'an',
      'the',
      'and',
      'or',
      'but',
      'i',
      'am',
      'my',
      'so',
      'also',
      'then',
      'plus',
      'really',
      'very',
      'just',
      'is',
      'was',
      'it',
      'of',
      'with',
      'to',
      'in',
      'on',
      'at',
      'for',
      'have',
      'had',
      'has',
    };
    var run = <int>[];
    void flush() {
      final meaningful = run.where((i) {
        final t = tokens[i];
        return !quickFillers.contains(t.text) &&
            !quickNegations.contains(t.text) &&
            !_clauseWords.contains(t.text);
      });
      if (meaningful.isNotEmpty) {
        var from = run.first, to = run.last;
        while (from < to && edges.contains(tokens[from].text)) {
          from++;
        }
        while (to > from && edges.contains(tokens[to].text)) {
          to--;
        }
        unknown.add(QuickUnknown(_words(from, to + 1)));
      }
      run = [];
    }

    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.used || t.kind == _Kind.stop || _clauseWords.contains(t.text)) {
        flush();
      } else {
        run.add(i);
      }
    }
    flush();
  }
}

bool _oneEditApart(String a, String b) {
  if (a == b) return false;
  if ((a.length - b.length).abs() > 1) return false;
  if (a.length == b.length) {
    final diff = [
      for (var i = 0; i < a.length; i++)
        if (a[i] != b[i]) i,
    ];
    if (diff.length == 1) return true;
    // Two letters swapped.
    return diff.length == 2 &&
        diff[1] == diff[0] + 1 &&
        a[diff[0]] == b[diff[1]] &&
        a[diff[1]] == b[diff[0]];
  }
  final (long, short) = a.length > b.length ? (a, b) : (b, a);
  var i = 0;
  while (i < short.length && long[i] == short[i]) {
    i++;
  }
  return long.substring(i + 1) == short.substring(i);
}
