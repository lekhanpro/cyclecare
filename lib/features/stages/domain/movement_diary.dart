import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';

// Baby movements diary.
//
// From the NHS page "Your baby's movements" (read December 2026):
//  - Most people start to feel movements between 16 and 24 weeks; tell the
//    midwife if nothing has been felt by 24 weeks.
//  - There is no set number of movements. Get to know your own baby's pattern.
//  - If movements slow down, stop or change, call the midwife or maternity
//    unit straight away, day or night. Do not wait until the next day, and do
//    not use a home doppler to check.
// https://www.nhs.uk/pregnancy/keeping-well/your-babys-movements/
//
// So the diary never counts towards a target and never reassures. It only
// keeps what someone noticed, so the usual pattern for this baby is easier
// to describe on the phone.

/// How a session felt next to what is usual for this baby.
enum MovementFeel {
  usual('Usual for my baby'),
  less('Less, slower or weaker'),
  different('Different in another way'),
  unsure('I am not sure');

  const MovementFeel(this.label);
  final String label;

  /// Anything but "usual" is a reason to call now.
  bool get callNow => this != usual;

  static MovementFeel? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// What the movements felt like. Words people use, none of them better.
enum MovementKind {
  kicks('Kicks'),
  rolls('Rolls'),
  flutters('Flutters'),
  swishes('Swishes'),
  hiccups('Hiccups'),
  pushes('Pushes');

  const MovementKind(this.label);
  final String label;

  static MovementKind? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// The part of the day a session started in.
enum DayPart {
  morning('Morning', 5, 12),
  afternoon('Afternoon', 12, 17),
  evening('Evening', 17, 22),
  night('Night', 22, 5);

  const DayPart(this.label, this.from, this.until);
  final String label;
  final int from, until;

  static DayPart of(DateTime at) {
    final h = at.hour;
    if (h >= 5 && h < 12) return morning;
    if (h >= 12 && h < 17) return afternoon;
    if (h >= 17 && h < 22) return evening;
    return night;
  }
}

/// One time someone paid attention to their baby's movements.
class MovementSession {
  const MovementSession({
    required this.id,
    required this.at,
    required this.feel,
    this.kinds = const {},
    this.note = '',
  });

  final String id;
  final DateTime at;
  final MovementFeel feel;
  final Set<MovementKind> kinds;
  final String note;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'feel': feel.name,
    if (kinds.isNotEmpty) 'kinds': [for (final k in kinds) k.name],
    if (note.isNotEmpty) 'note': note,
  };

  static MovementSession? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final at = readDate(json['at']);
    // Missing is never "usual": an unreadable feeling reads as unsure.
    final feel = MovementFeel.fromName(json['feel']) ?? MovementFeel.unsure;
    if (id is! String || at == null) return null;
    final raw = json['kinds'];
    return MovementSession(
      id: id,
      at: at,
      feel: feel,
      kinds: {
        if (raw is List)
          for (final k in raw)
            if (MovementKind.fromName(k) case final kind?) kind,
      },
      note: json['note'] is String ? json['note'] as String : '',
    );
  }
}

/// What is usual for this baby, described from the sessions noted as usual.
/// Words only: no count, no average, nothing to reach.
class MovementPattern {
  const MovementPattern({
    required this.usualSessions,
    required this.dayParts,
    required this.kinds,
    required this.days,
  });

  /// Sessions noted as usual in the window.
  final int usualSessions;

  /// Parts of the day noted, most often first.
  final List<DayPart> dayParts;

  /// Kinds of movement noted, most often first.
  final List<MovementKind> kinds;

  /// How many days the window covers.
  final int days;

  bool get isEmpty => usualSessions == 0;

  /// Too little to describe a pattern yet.
  bool get isEarly => usualSessions < 3;

  String? get whenLine => dayParts.isEmpty
      ? null
      : 'Often noticed: ${_join([for (final p in dayParts.take(2)) p.label.toLowerCase()])}.';

  String? get kindLine => kinds.isEmpty
      ? null
      : 'Often felt as: ${_join([for (final k in kinds.take(3)) k.label.toLowerCase()])}.';

  static String _join(List<String> words) => switch (words.length) {
    0 => '',
    1 => words.first,
    _ => '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}',
  };
}

abstract final class MovementRules {
  /// The NHS window for first feeling movements starts at 16 weeks.
  static const int firstWeek = 16;

  /// By 24 weeks, nothing felt yet is worth telling the midwife.
  static const int tellByWeek = 24;

  /// The window a pattern is described over.
  static const int patternDays = 14;

  static const String callAdvice =
      'If your baby is moving less, has stopped moving, or the pattern has '
      'changed, call your midwife or maternity unit straight away, day or '
      'night.';
  static const String noWait = 'Do not wait until tomorrow.';
  static const String noDoppler =
      'Do not use a home doppler or an app to check. A heartbeat does not '
      'mean your baby is well.';
  static const String noNumber =
      'There is no number of movements to reach. What matters is what is '
      'usual for your baby.';
  static const String by24 =
      'If you have not felt your baby move by 24 weeks, tell your midwife.';

  static const List<(String, String)> sources = [
    (
      "Your baby's movements (NHS)",
      'https://www.nhs.uk/pregnancy/keeping-well/your-babys-movements/',
    ),
  ];

  /// Sessions that belong to the pregnancy that started on [gestationStart],
  /// newest first. Notes from an earlier pregnancy are kept, never shown.
  static List<MovementSession> current(
    List<MovementSession> all,
    DateTime? gestationStart,
  ) => [
    for (final s in all)
      if (gestationStart == null || !calendarDay(s.at).isBefore(gestationStart))
        s,
  ]..sort((a, b) => b.at.compareTo(a.at));

  /// Describes the usual sessions in the [patternDays] up to [today].
  static MovementPattern pattern(
    List<MovementSession> sessions,
    DateTime today,
  ) {
    final from = addCalendarDays(today, -(patternDays - 1));
    final usual = [
      for (final s in sessions)
        if (s.feel == MovementFeel.usual &&
            !calendarDay(s.at).isBefore(from) &&
            !calendarDay(s.at).isAfter(today))
          s,
    ];
    final parts = <DayPart, int>{};
    final kinds = <MovementKind, int>{};
    for (final s in usual) {
      parts.update(DayPart.of(s.at), (n) => n + 1, ifAbsent: () => 1);
      for (final k in s.kinds) {
        kinds.update(k, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    List<T> ranked<T extends Enum>(Map<T, int> counts) =>
        (counts.keys.toList()..sort((a, b) {
          final byCount = counts[b]!.compareTo(counts[a]!);
          return byCount != 0 ? byCount : a.index.compareTo(b.index);
        }));
    return MovementPattern(
      usualSessions: usual.length,
      dayParts: ranked(parts),
      kinds: ranked(kinds),
      days: patternDays,
    );
  }

  /// The newest session asks for a call when it was not usual and was noted
  /// in the last day. Older notes are history, not a live alarm.
  static bool callNowFor(List<MovementSession> sessions, DateTime now) {
    if (sessions.isEmpty) return false;
    final latest = sessions.first;
    return latest.feel.callNow &&
        now.difference(latest.at) < const Duration(hours: 24);
  }
}
