import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';

// After birth: feeds, nappies and a recovery check.
//
// Sources, read December 2026, in our own words:
//  NHS  Breastfeeding: is my baby getting enough milk? (nappies)
//  NHS  Your body after the birth; Post-natal check; Postnatal depression
//  WHO  Recommendations on maternal and newborn care for a positive
//       postnatal experience (2022): danger signs for women after birth
//
// Timers are a convenience. A feed left running is closed as "time not
// noted" after [AfterBirthRules.forgottenAfter]; nothing is ever scored, and
// no feed or nappy number is a target.

enum FeedWay {
  left('Left'),
  right('Right'),
  both('Both sides'),
  bottle('Bottle');

  const FeedWay(this.label);
  final String label;

  static FeedWay? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

class FeedRecord {
  const FeedRecord({
    required this.id,
    required this.start,
    required this.way,
    this.end,
    this.timed = true,
  });

  final String id;
  final DateTime start;
  final FeedWay way;

  /// Null while running.
  final DateTime? end;

  /// False when a timer was left running and closed without a time, or the
  /// feed was noted without a timer.
  final bool timed;

  bool get running => end == null;

  /// Minutes, only for a feed that was timed to its end.
  int? get minutes =>
      end == null || !timed ? null : end!.difference(start).inMinutes;

  FeedRecord copyWith({DateTime? end, bool? timed, FeedWay? way}) => FeedRecord(
    id: id,
    start: start,
    way: way ?? this.way,
    end: end ?? this.end,
    timed: timed ?? this.timed,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'start': start.toIso8601String(),
    'way': way.name,
    if (end != null) 'end': end!.toIso8601String(),
    if (!timed) 'timed': false,
  };

  static FeedRecord? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final start = readDate(json['start']);
    final way = FeedWay.fromName(json['way']);
    if (id is! String || start == null || way == null) return null;
    return FeedRecord(
      id: id,
      start: start,
      way: way,
      end: readDate(json['end']),
      timed: json['timed'] != false,
    );
  }
}

enum NappyKind {
  wet('Wet'),
  dirty('Dirty'),
  both('Wet and dirty');

  const NappyKind(this.label);
  final String label;

  bool get isWet => this != dirty;
  bool get isDirty => this != wet;

  static NappyKind? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

class NappyRecord {
  const NappyRecord({required this.id, required this.at, required this.kind});

  final String id;
  final DateTime at;
  final NappyKind kind;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'kind': kind.name,
  };

  static NappyRecord? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final at = readDate(json['at']);
    final kind = NappyKind.fromName(json['kind']);
    if (id is! String || at == null || kind == null) return null;
    return NappyRecord(id: id, at: at, kind: kind);
  }
}

/// One part of recovery to look at.
enum RecoveryArea {
  bleeding('Bleeding', 'bleeding'),
  wound('Stitches or wound', 'self_check'),
  tummy('Tummy pain', 'stomach_pain'),
  breasts('Breasts or chest', 'tender_breasts'),
  peeing('Peeing and pooing', 'digestive_changes'),
  legs('Legs', 'muscle_pain'),
  head('Headache or sight', 'headache'),
  breathing('Breathing and heart', 'breathing'),
  temperature('Temperature', 'fever'),
  mood('How you feel', 'mood');

  const RecoveryArea(this.label, this.symbol);
  final String label;

  /// An AppSymbol name.
  final String symbol;
}

/// How an area is going. Missing is not "fine": an area left out is unknown.
enum RecoveryAnswer {
  settling('Getting better'),
  same('About the same'),
  worse('Worse or worrying');

  const RecoveryAnswer(this.label);
  final String label;

  static RecoveryAnswer? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// The warning sign that goes with an area, and what to do.
class RecoverySign {
  const RecoverySign(this.area, this.sign, {this.now = true});

  final RecoveryArea area;

  /// What to look for, in plain words.
  final String sign;

  /// Get help at once (true), or talk to a midwife, health visitor or GP
  /// soon (false).
  final bool now;
}

class RecoveryCheck {
  const RecoveryCheck({
    required this.id,
    required this.at,
    required this.answers,
  });

  final String id;
  final DateTime at;
  final Map<RecoveryArea, RecoveryAnswer> answers;

  List<RecoveryArea> get worse => [
    for (final a in RecoveryArea.values)
      if (answers[a] == RecoveryAnswer.worse) a,
  ];

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'answers': {for (final e in answers.entries) e.key.name: e.value.name},
  };

  static RecoveryCheck? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final at = readDate(json['at']);
    final raw = json['answers'];
    if (id is! String || at == null) return null;
    final answers = <RecoveryArea, RecoveryAnswer>{};
    if (raw is Map) {
      for (final area in RecoveryArea.values) {
        final answer = RecoveryAnswer.fromName(raw[area.name]);
        if (answer != null) answers[area] = answer;
      }
    }
    return RecoveryCheck(id: id, at: at, answers: answers);
  }
}

/// Today's nappies, as facts. No target is drawn from them.
typedef NappyDay = ({int wet, int dirty});

abstract final class AfterBirthRules {
  /// A feed timer still running after this long was probably forgotten.
  static const Duration forgottenAfter = Duration(hours: 3);

  /// The log is offered for the first year after a birth.
  static const int months = 12;

  static List<FeedRecord> closeForgotten(
    List<FeedRecord> feeds,
    DateTime now,
  ) => [
    for (final f in feeds)
      if (f.running && now.difference(f.start) >= forgottenAfter)
        f.copyWith(end: f.start, timed: false)
      else
        f,
  ];

  static FeedRecord? running(List<FeedRecord> feeds) =>
      feeds.where((f) => f.running).firstOrNull;

  static List<FeedRecord> feedsOn(List<FeedRecord> feeds, DateTime day) => [
    for (final f in feeds)
      if (calendarDaysBetween(calendarDay(f.start), day) == 0) f,
  ];

  static NappyDay nappiesOn(List<NappyRecord> nappies, DateTime day) {
    var wet = 0, dirty = 0;
    for (final n in nappies) {
      if (calendarDaysBetween(calendarDay(n.at), day) != 0) continue;
      if (n.kind.isWet) wet++;
      if (n.kind.isDirty) dirty++;
    }
    return (wet: wet, dirty: dirty);
  }

  /// The side to offer first, from the last breast feed. A suggestion only.
  static FeedWay? lastSide(List<FeedRecord> feeds) {
    for (final f in feeds) {
      if (f.way == FeedWay.left || f.way == FeedWay.right) return f.way;
    }
    return null;
  }

  /// Signs to act on, for the areas marked worse.
  static List<RecoverySign> signsFor(Iterable<RecoveryArea> areas) {
    final wanted = areas.toSet();
    return [
      for (final s in recoverySigns)
        if (wanted.contains(s.area)) s,
    ];
  }

  /// NHS: what nappies tell you about feeding, from day 5 on. Shown as
  /// information to compare against, never as a goal.
  static const String nappyGuide =
      'From about day 5, the NHS says to expect at least 6 wet nappies a day '
      'and at least 2 soft yellow poos. Fewer than that, or dark pee, is '
      'worth telling your midwife or health visitor.';

  static const String feedGuide =
      'Feed when your baby seems hungry. There is no set number of feeds or '
      'minutes to reach, and timing is optional.';

  /// Signposting only. The Edinburgh Postnatal Depression Scale is copyright
  /// and is not reproduced here.
  static const List<String> moodSignpost = [
    'Feeling teary or low in the first two weeks is common. If it lasts '
        'longer, or starts later, talk to your health visitor, midwife or GP.',
    'They may ask a few questions about how you have felt lately. It is '
        'there to help, and you can be honest.',
    'Partners can feel low after a birth too.',
  ];

  static const List<(String, String)> sources = [
    (
      'Is my baby getting enough milk? (NHS)',
      'https://www.nhs.uk/baby/breastfeeding-and-bottle-feeding/breastfeeding/enough-milk/',
    ),
    (
      'Your post-pregnancy body (NHS)',
      'https://www.nhs.uk/conditions/baby/support-and-services/your-post-pregnancy-body/',
    ),
    (
      'Your 6-week postnatal check (NHS)',
      'https://www.nhs.uk/conditions/baby/support-and-services/your-6-week-postnatal-check/',
    ),
    (
      'Postnatal depression (NHS)',
      'https://www.nhs.uk/mental-health/conditions/post-natal-depression/overview/',
    ),
    (
      'Recommendations on maternal and newborn care for a positive postnatal '
          'experience (WHO, 2022)',
      'https://www.who.int/publications/i/item/9789240045989',
    ),
  ];
}

/// Warning signs after a birth, by area (NHS and WHO, above).
const List<RecoverySign> recoverySigns = [
  RecoverySign(
    RecoveryArea.bleeding,
    'Soaking a pad in an hour or less, passing large clots, or bleeding '
    'that gets heavier instead of lighter.',
  ),
  RecoverySign(RecoveryArea.bleeding, 'Discharge that smells bad.', now: false),
  RecoverySign(
    RecoveryArea.wound,
    'Stitches or a wound that is red, hot, swollen, leaking or opening, or '
    'pain that is getting worse.',
  ),
  RecoverySign(
    RecoveryArea.tummy,
    'Severe tummy pain, or pain that keeps getting worse.',
  ),
  RecoverySign(
    RecoveryArea.breasts,
    'A hard, red, painful area on a breast with a temperature or feeling '
    'unwell.',
    now: false,
  ),
  RecoverySign(
    RecoveryArea.peeing,
    'Not being able to pee, pain when peeing, or leaking poo.',
    now: false,
  ),
  RecoverySign(
    RecoveryArea.legs,
    'Pain, swelling, warmth or redness in one leg, often the calf.',
  ),
  RecoverySign(
    RecoveryArea.head,
    'A severe headache, changes in your sight, or a fit.',
  ),
  RecoverySign(
    RecoveryArea.breathing,
    'Being short of breath, chest pain or a racing heart.',
  ),
  RecoverySign(
    RecoveryArea.temperature,
    'A temperature of 38 °C or higher, shivering, or feeling very unwell.',
  ),
  RecoverySign(
    RecoveryArea.mood,
    'Thoughts of harming yourself or your baby, or feeling you cannot cope.',
  ),
  RecoverySign(
    RecoveryArea.mood,
    'Feeling low, anxious or numb most days for more than two weeks.',
    now: false,
  ),
];
