import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../../core/utils/calendar_day.dart';
import 'partner_help.dart';
import 'space_catalog.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The shared space of one link
//
// Each phone writes one half and sends it whole, so a half has one writer and
// two halves never conflict. What a person sees is worked out from both, by
// [SpaceView.of], every time; nothing merged is stored.
//
// Two rules decide the rest:
//
//  * [SpaceView] is all the interface gets. It says nothing about an answer of
//    the other person until this phone holds one to the same question, not even
//    that something is there. Nothing in it says when the other person did
//    anything.
//  * Nothing here reads the tracker, and the tracker never reads this.
//
// A half is always the whole truth of its writer: what is left out is gone from
// the other phone too, without a trace to clean up. Only the other person's
// plan needs a word ([SpaceHalf.removed]), because its writer is the one who
// has to leave it out.
// ─────────────────────────────────────────────────────────────────────────────

/// What a person said to a plan. Ids are on the wire: never rename.
enum PlanAnswer {
  yes('Yes'),
  another('Another day'),
  no('Not this one');

  const PlanAnswer(this.label);
  final String label;

  static PlanAnswer? fromId(Object? id) => values.asNameMap()[id];
}

/// What the partner said to a request. Both are ordinary answers.
enum AskReply {
  onIt('on_it', 'On it'),
  notToday('not_today', 'Not today, sorry');

  const AskReply(this.id, this.label);
  final String id;
  final String label;

  static AskReply? fromId(Object? id) {
    for (final reply in values) {
      if (reply.id == id) return reply;
    }
    return null;
  }
}

/// Why something was not written down, in words for the person.
class SpaceRefusal implements Exception {
  const SpaceRefusal(this.message);
  final String message;
  @override
  String toString() => message;
}

/// How much fits. Checked when writing, and again on whatever arrives.
abstract final class SpaceLimits {
  static const line = 140;
  static const planWords = 60;
  static const plans = 20;
  static const skips = 50;
  static const asksOpen = 3;
  static const asksPerDay = 6;
  static const answersPerRound = 5;

  /// A whole half as JSON.
  static const bytes = 12000;

  /// A number further ahead than this is refused: a broken app could otherwise
  /// win every tie for ever.
  static const stampJump = 1000000;
}

/// One line of plain text: no control characters, nothing that turns the
/// direction of the text around it, at most [max] characters.
String cleanLine(String text, int max) {
  final kept = <int>[];
  for (final c in text.runes) {
    if (c == 0x09 || c == 0x0A || c == 0x0D) {
      kept.add(0x20);
    } else if (c < 0x20 ||
        (c >= 0x7F && c < 0xA0) ||
        c == 0x061C ||
        c == 0x200E ||
        c == 0x200F ||
        c == 0xFEFF ||
        (c >= 0x2028 && c <= 0x202E) ||
        (c >= 0x2060 && c <= 0x2069) ||
        // Half of a pair: it cannot be written as UTF-8.
        (c >= 0xD800 && c <= 0xDFFF)) {
      continue;
    } else {
      kept.add(c);
    }
  }
  final line = String.fromCharCodes(
    kept,
  ).replaceAll(RegExp(' {2,}'), ' ').trim();
  return line.runes.length <= max
      ? line
      : String.fromCharCodes(line.runes.take(max)).trim();
}

String spaceDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime? _dayFrom(Object? text) =>
    text is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)
    ? DateTime.tryParse(text)
    : null;

final _id = RegExp(r'^[a-z0-9_]{1,16}$');
bool _isId(Object? value) => value is String && _id.hasMatch(value);

final _random = Random.secure();

/// Eight random characters: enough that two phones never pick the same.
String _newId() {
  const letters = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return [
    for (var i = 0; i < 8; i++) letters[_random.nextInt(letters.length)],
  ].join();
}

class SpaceAnswer {
  const SpaceAnswer(this.question, this.pick, this.line, this.stamp);
  final String question;
  final String pick;
  final String line;
  final int stamp;
}

class SpacePlan {
  const SpacePlan(this.id, this.idea, this.words, this.day, this.stamp);
  final String id;

  /// A [planIdeas] id, or [ownPlanIdea] for one in the person's own words.
  final String idea;
  final String words;

  /// The day its writer first had in mind, if any.
  final DateTime? day;
  final int stamp;
}

/// What the writer of a half says about one plan, whoever wrote the plan.
class PlanMark {
  const PlanMark({
    this.answer,
    this.answerStamp = 0,
    this.day,
    this.dayStamp = 0,
  });
  final PlanAnswer? answer;
  final int answerStamp;
  final DateTime? day;
  final int dayStamp;
}

/// "Tonight I would like". For one calendar day, and gone at midnight.
class SpaceAsk {
  const SpaceAsk(this.id, this.wish, this.day, this.stamp);
  final String id;
  final HelpIdea wish;
  final DateTime day;
  final int stamp;
}

/// Everything one person has written in the space of one link.
class SpaceHalf {
  const SpaceHalf({
    this.needs = version,
    this.bank = questionBank,
    this.on = false,
    this.epoch = 0,
    this.stamp = 0,
    this.picksOnly = false,
    this.answers = const [],
    this.skips = const {},
    this.plans = const [],
    this.marks = const {},
    this.asks = const [],
    this.replies = const {},
    this.removed = const {},
  });

  /// What this app writes and can read.
  static const version = 1;

  /// The oldest reader that understands this half.
  final int needs;

  /// The newest question set its writer has.
  final int bank;
  final bool on;

  /// Goes up each time the space is turned off, so that the other phone clears
  /// up even when it was off for a moment only.
  final int epoch;

  /// A counter, not a clock: one more than anything seen on either side.
  final int stamp;

  /// No typed lines, in either direction.
  final bool picksOnly;
  final List<SpaceAnswer> answers;

  /// Question to stamp.
  final Map<String, int> skips;
  final List<SpacePlan> plans;
  final Map<String, PlanMark> marks;
  final List<SpaceAsk> asks;
  final Map<String, (AskReply, int)> replies;

  /// The other person's plans that this person took away.
  final Map<String, int> removed;

  bool get isEmpty =>
      answers.isEmpty &&
      skips.isEmpty &&
      plans.isEmpty &&
      marks.isEmpty &&
      asks.isEmpty &&
      replies.isEmpty &&
      removed.isEmpty;

  SpaceHalf copyWith({
    bool? on,
    int? epoch,
    int? stamp,
    bool? picksOnly,
    List<SpaceAnswer>? answers,
    Map<String, int>? skips,
    List<SpacePlan>? plans,
    Map<String, PlanMark>? marks,
    List<SpaceAsk>? asks,
    Map<String, (AskReply, int)>? replies,
    Map<String, int>? removed,
  }) => SpaceHalf(
    on: on ?? this.on,
    epoch: epoch ?? this.epoch,
    stamp: stamp ?? this.stamp,
    picksOnly: picksOnly ?? this.picksOnly,
    answers: answers ?? this.answers,
    skips: skips ?? this.skips,
    plans: plans ?? this.plans,
    marks: marks ?? this.marks,
    asks: asks ?? this.asks,
    replies: replies ?? this.replies,
    removed: removed ?? this.removed,
  );

  /// The same person, with nothing written.
  SpaceHalf cleared() => SpaceHalf(
    needs: needs,
    bank: bank,
    on: on,
    epoch: epoch,
    stamp: stamp,
    picksOnly: picksOnly,
  );

  Map<String, Object?> toJson() => {
    'v': version,
    'mv': needs,
    'b': bank,
    'on': on ? 1 : 0,
    'e': epoch,
    's': stamp,
    if (picksOnly) 'po': 1,
    if (answers.isNotEmpty)
      'an': [
        for (final a in answers) [a.question, a.pick, a.line, a.stamp],
      ],
    if (skips.isNotEmpty)
      'sk': [
        for (final e in skips.entries) [e.key, e.value],
      ],
    if (plans.isNotEmpty)
      'pl': [
        for (final p in plans)
          [
            p.id,
            p.idea,
            p.words,
            p.day == null ? '' : spaceDay(p.day!),
            p.stamp,
          ],
      ],
    if (marks.isNotEmpty)
      'mk': {
        for (final MapEntry(:key, value: m) in marks.entries)
          key: {
            if (m.answer != null) 'r': [m.answer!.name, m.answerStamp],
            if (m.dayStamp > 0)
              'd': [m.day == null ? '' : spaceDay(m.day!), m.dayStamp],
          },
      },
    if (asks.isNotEmpty)
      'rq': [
        for (final a in asks) [a.id, a.wish.name, spaceDay(a.day), a.stamp],
      ],
    if (replies.isNotEmpty)
      'rp': {
        for (final MapEntry(:key, value: (reply, stamp)) in replies.entries)
          key: [reply.id, stamp],
      },
    if (removed.isNotEmpty)
      'rm': [
        for (final e in removed.entries) [e.key, e.value],
      ],
  };

  /// Reads a half and trusts nothing in it: unknown ids, odd shapes and
  /// anything past the limits are left out, one by one.
  static SpaceHalf fromJson(Map<String, dynamic> j) {
    int number(Object? v) => v is num && v.isFinite && v >= 0 ? v.toInt() : 0;
    final stamp = number(j['s']);
    // Nothing in a half can be newer than the half.
    int stampOf(Object? v) => min(number(v), stamp);
    List<List<Object?>> rows(String key, int length, int limit) => [
      if (j[key] case final List list)
        for (final row in list.take(limit))
          if (row is List && row.length >= length && _isId(row[0]))
            row.cast<Object?>(),
    ];
    Map<String, Object?> entries(String key, int limit) => {
      if (j[key] case final Map map)
        for (final e in map.entries.take(limit))
          if (_isId(e.key)) e.key as String: e.value,
    };

    final answers = <String, SpaceAnswer>{};
    for (final [q, pick, line, s, ...] in rows('an', 4, 30)) {
      // A question or pick this app does not have cannot be shown.
      if (!(questionById(q as String)?.picks.contains(pick) ?? false)) continue;
      answers[q] = SpaceAnswer(
        q,
        pick as String,
        line is String ? cleanLine(line, SpaceLimits.line) : '',
        stampOf(s),
      );
    }
    final plans = <String, SpacePlan>{};
    for (final [id, idea, words, day, s, ...] in rows(
      'pl',
      5,
      SpaceLimits.plans,
    )) {
      final text = words is String
          ? cleanLine(words, SpaceLimits.planWords)
          : '';
      if (idea == ownPlanIdea ? text.isEmpty : !planIdeas.containsKey(idea)) {
        continue;
      }
      plans[id as String] = SpacePlan(
        id,
        idea as String,
        text,
        _dayFrom(day),
        stampOf(s),
      );
    }
    final marks = <String, PlanMark>{};
    entries('mk', SpaceLimits.plans * 2).forEach((id, value) {
      if (value is! Map) return;
      final r = value['r'];
      final d = value['d'];
      final answer = r is List && r.length >= 2
          ? PlanAnswer.fromId(r[0])
          : null;
      final dayStamp = d is List && d.length >= 2 ? stampOf(d[1]) : 0;
      if (answer == null && dayStamp == 0) return;
      marks[id] = PlanMark(
        answer: answer,
        answerStamp: answer == null ? 0 : stampOf((r as List)[1]),
        day: dayStamp == 0 ? null : _dayFrom((d as List)[0]),
        dayStamp: dayStamp,
      );
    });
    final asks = <String, SpaceAsk>{};
    for (final [id, wish, day, s, ...] in rows('rq', 4, SpaceLimits.asksOpen)) {
      if ((HelpIdea.fromId(wish), _dayFrom(day)) case (
        final HelpIdea idea,
        final DateTime on,
      )) {
        asks[id as String] = SpaceAsk(id, idea, on, stampOf(s));
      }
    }
    final replies = <String, (AskReply, int)>{};
    entries('rp', SpaceLimits.asksPerDay).forEach((id, value) {
      if (value is! List || value.length < 2) return;
      if (AskReply.fromId(value[0]) case final reply?) {
        replies[id] = (reply, stampOf(value[1]));
      }
    });
    return SpaceHalf(
      needs: max(1, number(j['mv'])),
      bank: number(j['b']),
      on: j['on'] == 1,
      epoch: number(j['e']),
      stamp: stamp,
      picksOnly: j['po'] == 1,
      answers: [...answers.values],
      skips: {
        for (final row in rows('sk', 2, SpaceLimits.skips))
          row[0]! as String: stampOf(row[1]),
      },
      plans: [...plans.values],
      marks: marks,
      asks: [...asks.values],
      replies: replies,
      removed: {
        for (final row in rows('rm', 2, SpaceLimits.plans * 2))
          row[0]! as String: stampOf(row[1]),
      },
    );
  }
}

/// How long a question stays in front. Both phones count the same way from the
/// calendar, so a question that nobody answers simply makes room.
const roundDays = 4;

/// Answers leave both phones after this many rounds.
const _answerRounds = 3;

/// A question does not come back for this many rounds.
const _restRounds = 30;

int spaceRound(DateTime today) =>
    calendarDaysBetween(DateTime(2026), today) ~/ roundDays;

/// The questions in the order this link goes through them: the same on both
/// phones, different for every couple.
List<SpaceQuestion> questionOrder(String linkId, int bank) {
  final keyed = [
    for (final q in spaceQuestions)
      if (q.since <= bank)
        (sha256.convert(utf8.encode('$linkId|${q.id}')).toString(), q),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, q) in keyed) q];
}

/// What one phone keeps about the space of one link. Never handed to the
/// interface, which gets a [SpaceView].
class SpaceState {
  const SpaceState({
    this.mine = const SpaceHalf(),
    this.theirsAsReceived,
    this.theirs,
    this.asked = const {},
    this.passed = const {},
    this.moves = 0,
    this.sentStamp = 0,
    this.sentAt,
    this.asksOn,
    this.asksCount = 0,
  });

  final SpaceHalf mine;

  /// Kept as it came, so that keys only a newer app knows survive an update.
  final Map<String, dynamic>? theirsAsReceived;
  final SpaceHalf? theirs;

  /// Questions this person answered, skipped or took back, and the round. Only
  /// on this phone.
  final Map<String, int> asked;

  /// Questions the other person skipped, with the moment of this phone's own
  /// use when it heard of it. They are left out from the next move on: a
  /// question that vanished from the screen by itself would say who did it.
  final Map<String, String> passed;
  final int moves;

  final int sentStamp;
  final DateTime? sentAt;

  /// The day [asksCount] is about.
  final DateTime? asksOn;
  final int asksCount;

  SpaceState copyWith({
    SpaceHalf? mine,
    Map<String, int>? asked,
    Map<String, String>? passed,
    int? moves,
    int? sentStamp,
    DateTime? sentAt,
    DateTime? asksOn,
    int? asksCount,
  }) => SpaceState(
    mine: mine ?? this.mine,
    theirsAsReceived: theirsAsReceived,
    theirs: theirs,
    asked: asked ?? this.asked,
    passed: passed ?? this.passed,
    moves: moves ?? this.moves,
    sentStamp: sentStamp ?? this.sentStamp,
    sentAt: sentAt ?? this.sentAt,
    asksOn: asksOn ?? this.asksOn,
    asksCount: asksCount ?? this.asksCount,
  );

  SpaceState _withTheirs(Map<String, dynamic> received) => SpaceState(
    mine: mine,
    theirsAsReceived: received,
    theirs: SpaceHalf.fromJson(received),
    asked: asked,
    passed: passed,
    moves: moves,
    sentStamp: sentStamp,
    sentAt: sentAt,
    asksOn: asksOn,
    asksCount: asksCount,
  );

  // ── Sending ───────────────────────────────────────────────────────────────

  /// Whether this person has ever turned the space on. Before that nothing
  /// about it leaves the phone.
  bool get everOn => mine.on || mine.stamp > 0;

  /// The server forgets a reply after 35 days, so one that still says
  /// something goes out again well before.
  bool needsSending(DateTime now) =>
      everOn &&
      (mine.stamp != sentStamp ||
          (mine.on &&
              !mine.isEmpty &&
              (sentAt == null || now.difference(sentAt!).inDays >= 14)));

  SpaceState sent(int stamp, DateTime now) =>
      copyWith(sentStamp: stamp, sentAt: now);

  // ── Receiving ─────────────────────────────────────────────────────────────

  /// Takes in the other half. An older or broken one changes nothing.
  SpaceState receive(Map<String, dynamic> received, DateTime today) {
    final half = SpaceHalf.fromJson(received);
    if (half.stamp < (theirs?.stamp ?? 0)) return this;
    if (half.stamp > mine.stamp + SpaceLimits.stampJump) return this;
    final offNow = !half.on;
    final offBetween = theirs != null && half.epoch != theirs!.epoch;
    var next = _withTheirs(
      // Off here means the words of the other person are not kept here.
      mine.on ? received : _contentless(received),
    );
    if ((offNow || offBetween) && !mine.isEmpty) {
      // Turned off over there takes it off both phones.
      next = next._write(next.mine.cleared());
    }
    final heard = '${spaceRound(today)}.$moves';
    next = next.copyWith(
      passed: {for (final q in next.theirs!.skips.keys) q: passed[q] ?? heard},
    );
    return next.settled(today);
  }

  static const _signs = {'v', 'mv', 'b', 'on', 'e', 's', 'po'};
  static Map<String, dynamic> _contentless(Map<String, dynamic> half) => {
    for (final e in half.entries)
      if (_signs.contains(e.key)) e.key: e.value,
  };

  // ── Writing ───────────────────────────────────────────────────────────────

  int get _nextStamp => max(mine.stamp, theirs?.stamp ?? 0) + 1;

  SpaceState _write(SpaceHalf half) {
    final next = copyWith(mine: half.copyWith(stamp: _nextStamp));
    if (utf8.encode(jsonEncode(next.mine.toJson())).length >
        SpaceLimits.bytes) {
      throw const SpaceRefusal('That is full. Take something off first.');
    }
    return next;
  }

  /// Lets go of what is over: old answers, past plans and requests, and marks
  /// on things that are not there any more.
  SpaceState settled(DateTime today) {
    final round = spaceRound(today);
    final visible = {
      for (final p in _plans(this))
        if (!_isPast(_dayOf(p.$1, p.$2), today)) p.$1.id,
    };
    final half = mine.copyWith(
      answers: [
        for (final a in mine.answers)
          if (round - (asked[a.question] ?? round) < _answerRounds) a,
      ],
      skips: {
        for (final e in mine.skips.entries)
          if (round - (asked[e.key] ?? round) < _restRounds) e.key: e.value,
      },
      plans: [
        for (final p in mine.plans)
          if (visible.contains(p.id)) p,
      ],
      marks: {
        for (final e in mine.marks.entries)
          if (visible.contains(e.key)) e.key: e.value,
      },
      asks: [
        for (final a in mine.asks)
          if (!a.day.isBefore(calendarDay(today))) a,
      ],
      replies: {
        for (final e in mine.replies.entries)
          if (theirs?.asks.any((a) => a.id == e.key) ?? false) e.key: e.value,
      },
      removed: {
        for (final e in mine.removed.entries)
          if (theirs?.plans.any((p) => p.id == e.key) ?? false) e.key: e.value,
      },
    );
    final next = copyWith(
      asked: {
        for (final e in asked.entries)
          if (round - e.value < _restRounds) e.key: e.value,
      },
    );
    int size(SpaceHalf h) =>
        h.answers.length +
        h.skips.length +
        h.plans.length +
        h.marks.length +
        h.asks.length +
        h.replies.length +
        h.removed.length;
    return size(half) == size(mine) ? next : next._write(half);
  }

  SpaceState turnedOn() => mine.on ? this : _write(mine.copyWith(on: true));

  /// Off, with everything both people wrote gone from this phone. The other
  /// phone does the same when it hears of it.
  SpaceState turnedOff() {
    if (!mine.on) return this;
    final off = SpaceState(
      mine: mine.cleared().copyWith(on: false, epoch: mine.epoch + 1),
      theirsAsReceived: theirsAsReceived,
      theirs: theirs,
      asked: asked,
      sentStamp: sentStamp,
      sentAt: sentAt,
      asksOn: asksOn,
      asksCount: asksCount,
    );
    final received = theirsAsReceived;
    return (received == null ? off : off._withTheirs(_contentless(received)))
        ._write(off.mine);
  }

  /// Nothing left but this person's own switches. For a link that ended over
  /// there: the words go, and the page looks as it does on a quiet day.
  SpaceState emptied() => mine.isEmpty && theirs == null
      ? this
      : SpaceState(
          mine: SpaceHalf(
            on: mine.on,
            stamp: mine.stamp,
            picksOnly: mine.picksOnly,
          ),
        );

  SpaceState withPicksOnly(bool value) =>
      value == mine.picksOnly ? this : _write(mine.copyWith(picksOnly: value));

  bool get _noLines => mine.picksOnly || (theirs?.picksOnly ?? false);

  SpaceState answered(
    String question,
    String pick,
    String line,
    DateTime today,
  ) {
    final known = questionById(question);
    if (known == null || !known.picks.contains(pick)) return this;
    if (mine.answers.any((a) => a.question == question)) return this;
    final stamp = _nextStamp;
    return copyWith(
      asked: {...asked, question: spaceRound(today)},
      moves: moves + 1,
    )._write(
      mine.copyWith(
        answers: [
          ...mine.answers,
          SpaceAnswer(
            question,
            pick,
            _noLines ? '' : cleanLine(line, SpaceLimits.line),
            stamp,
          ),
        ],
      ),
    );
  }

  SpaceState skipped(String question, DateTime today) {
    if (questionById(question) == null) return this;
    final skips = {...mine.skips, question: _nextStamp};
    return copyWith(
      asked: {...asked, question: spaceRound(today)},
      moves: moves + 1,
    )._write(
      mine.copyWith(
        skips: {
          for (final e in skips.entries.skip(
            max(0, skips.length - SpaceLimits.skips),
          ))
            e.key: e.value,
        },
      ),
    );
  }

  /// Removes one's own answer, here and there. The question does not come back.
  SpaceState tookBack(String question) =>
      mine.answers.any((a) => a.question == question)
      ? _write(
          mine.copyWith(
            answers: [
              for (final a in mine.answers)
                if (a.question != question) a,
            ],
          ),
        )
      : this;

  SpaceState plannedNew(String idea, String words, DateTime? day) {
    final typed = idea == ownPlanIdea;
    final text = typed ? cleanLine(words, SpaceLimits.planWords) : '';
    if (typed ? text.isEmpty || _noLines : !planIdeas.containsKey(idea)) {
      return this;
    }
    if (mine.plans.length >= SpaceLimits.plans) {
      throw const SpaceRefusal('That is full. Take something off first.');
    }
    return _write(
      mine.copyWith(
        plans: [
          ...mine.plans,
          SpacePlan(
            _newId(),
            idea,
            text,
            day == null ? null : calendarDay(day),
            _nextStamp,
          ),
        ],
      ),
    );
  }

  SpaceState _mark(String plan, PlanMark Function(PlanMark old) change) =>
      _plans(this).any((p) => p.$1.id == plan)
      ? _write(
          mine.copyWith(
            marks: {
              ...mine.marks,
              plan: change(mine.marks[plan] ?? const PlanMark()),
            },
          ),
        )
      : this;

  SpaceState answeredPlan(String plan, PlanAnswer answer) => _mark(
    plan,
    (old) => PlanMark(
      answer: answer,
      answerStamp: _nextStamp,
      day: old.day,
      dayStamp: old.dayStamp,
    ),
  );

  /// A new day for a plan. Whoever names it has said yes to it.
  SpaceState movedPlan(String plan, DateTime? day) => _mark(
    plan,
    (old) => PlanMark(
      day: day == null ? null : calendarDay(day),
      dayStamp: _nextStamp,
    ),
  );

  /// Takes a plan away from both phones, whoever wrote it.
  SpaceState removedPlan(String plan) {
    final own = mine.plans.any((p) => p.id == plan);
    final other = theirs?.plans.any((p) => p.id == plan) ?? false;
    if (!own && !other) return this;
    return _write(
      mine.copyWith(
        plans: [
          for (final p in mine.plans)
            if (p.id != plan) p,
        ],
        marks: {...mine.marks}..remove(plan),
        removed: other ? {...mine.removed, plan: _nextStamp} : null,
      ),
    );
  }

  SpaceState askedFor(HelpIdea wish, DateTime today) {
    final day = calendarDay(today);
    final open = [
      for (final a in mine.asks)
        if (a.day == day) a,
    ];
    if (open.any((a) => a.wish == wish)) return this;
    final count = asksOn == day ? asksCount : 0;
    if (open.length >= SpaceLimits.asksOpen) {
      throw const SpaceRefusal(
        'Three things for one evening. Take one off first.',
      );
    }
    if (count >= SpaceLimits.asksPerDay) {
      throw const SpaceRefusal('That was a lot for today. Try again tomorrow.');
    }
    return copyWith(asksOn: day, asksCount: count + 1)._write(
      mine.copyWith(asks: [...open, SpaceAsk(_newId(), wish, day, _nextStamp)]),
    );
  }

  SpaceState unasked(String ask) => mine.asks.any((a) => a.id == ask)
      ? _write(
          mine.copyWith(
            asks: [
              for (final a in mine.asks)
                if (a.id != ask) a,
            ],
          ),
        )
      : this;

  SpaceState replied(String ask, AskReply reply) =>
      theirs?.asks.any((a) => a.id == ask) ?? false
      ? _write(
          mine.copyWith(replies: {...mine.replies, ask: (reply, _nextStamp)}),
        )
      : this;

  // ── Storage ───────────────────────────────────────────────────────────────

  Map<String, Object?> toJson() => {
    'mine': mine.toJson(),
    if (theirsAsReceived != null) 'theirs': theirsAsReceived,
    if (asked.isNotEmpty) 'asked': asked,
    if (passed.isNotEmpty) 'passed': passed,
    'moves': moves,
    'sent': sentStamp,
    if (sentAt != null) 'sent_at': sentAt!.toUtc().toIso8601String(),
    if (asksOn != null) 'asks': [spaceDay(asksOn!), asksCount],
  };

  static SpaceState fromJson(Map<String, dynamic> j) {
    final theirs = (j['theirs'] as Map?)?.cast<String, dynamic>();
    final asks = j['asks'] as List?;
    return SpaceState(
      mine: SpaceHalf.fromJson((j['mine'] as Map).cast<String, dynamic>()),
      theirsAsReceived: theirs,
      theirs: theirs == null ? null : SpaceHalf.fromJson(theirs),
      asked: (j['asked'] as Map? ?? const {}).cast<String, int>(),
      passed: (j['passed'] as Map? ?? const {}).cast<String, String>(),
      moves: (j['moves'] as num? ?? 0).toInt(),
      sentStamp: (j['sent'] as num? ?? 0).toInt(),
      sentAt: DateTime.tryParse(j['sent_at'] as String? ?? '')?.toLocal(),
      asksOn: _dayFrom(asks?.first),
      asksCount: (asks?.last as num? ?? 0).toInt(),
    );
  }
}

/// Every plan both people can see, with whether this phone wrote it. A plan
/// taken away by the person who did not write it is gone at once.
Iterable<(SpacePlan, bool)> _plans(SpaceState s) sync* {
  final theirs = s.theirs;
  for (final p in s.mine.plans) {
    if (!(theirs?.removed.containsKey(p.id) ?? false)) yield (p, true);
  }
  for (final p in theirs?.plans ?? const <SpacePlan>[]) {
    if (s.mine.removed.containsKey(p.id)) continue;
    if (!s.mine.plans.any((own) => own.id == p.id)) yield (p, false);
  }
}

/// Marks lose to later ones by stamp. Two people who chose at the same moment
/// have the same stamp: then the plan's own day loses to a mark, and between
/// two marks the one of the plan's writer stands, on both phones.
extension on SpaceState {
  ({DateTime? day, int stamp, bool byMe}) _dayDetails(SpacePlan p, bool own) {
    var best = (day: p.day, stamp: p.stamp, byMe: own);
    final writers = own
        ? [(theirs?.marks[p.id], false), (mine.marks[p.id], true)]
        : [(mine.marks[p.id], true), (theirs?.marks[p.id], false)];
    for (final (mark, byMe) in writers) {
      if (mark != null && mark.dayStamp > 0 && mark.dayStamp >= best.stamp) {
        best = (day: mark.day, stamp: mark.dayStamp, byMe: byMe);
      }
    }
    return best;
  }

  DateTime? _dayOf(SpacePlan p, bool own) => _dayDetails(p, own).day;
}

bool _isPast(DateTime? day, DateTime today) =>
    day != null && day.isBefore(calendarDay(today));

// ── What a person sees ──────────────────────────────────────────────────────

/// Whether the space can be used right now, and if not, whose sentence to show.
enum SpaceGate {
  /// This person has not turned it on.
  off,

  /// One sentence for every cause on the other side: an older app, not turned
  /// on, paused, stopped. Which one it is is nobody's business.
  closed,

  /// Owner only: their own pause covers this too.
  paused,

  /// Owner only: sharing waits for them after a change in their life.
  held,

  /// The other phone writes something this version cannot read.
  update,
  open,
}

/// A question both have answered.
class OpenedAnswers {
  const OpenedAnswers(this.question, this.mine, this.theirs);
  final SpaceQuestion question;
  final ({SpacePick pick, String line}) mine;
  final ({SpacePick pick, String line}) theirs;
}

class PlanView {
  const PlanView({
    required this.id,
    required this.symbol,
    required this.title,
    required this.day,
    required this.ownIdea,
    required this.fromThem,
    required this.mine,
    required this.theirs,
  });
  final String id;
  final String symbol;
  final String title;
  final DateTime? day;

  /// This phone wrote the plan.
  final bool ownIdea;

  /// The other person spoke last: it is their plan, or their new day for it.
  final bool fromThem;

  /// What was said to the plan and the day as they are now. Null where nothing
  /// was, which for whoever spoke last is a yes already.
  final PlanAnswer? mine;
  final PlanAnswer? theirs;

  /// Both want it.
  bool get agreed {
    bool yes(PlanAnswer? said, {required bool spokeLast}) =>
        said == PlanAnswer.yes || (said == null && spokeLast);
    return yes(mine, spokeLast: !fromThem) && yes(theirs, spokeLast: fromThem);
  }

  List<Object?> get _facts => [
    id,
    symbol,
    title,
    day == null ? null : spaceDay(day!),
    ownIdea,
    fromThem,
    mine?.name,
    theirs?.name,
  ];
}

class AskView {
  const AskView(this.id, this.wish, this.reply);
  final String id;
  final HelpIdea wish;
  final AskReply? reply;
}

/// Everything the interface may know about a space.
///
/// It is the only thing handed out, so a widget cannot show, hint at or time an
/// answer that is not this person's to see yet: two states that differ only in
/// that give equal views. `shared_space_test.dart` checks it with random edits.
class SpaceView {
  const SpaceView._({
    required this.gate,
    required this.isOwner,
    this.question,
    this.saved = const [],
    this.opened = const [],
    this.plans = const [],
    this.asks = const [],
    this.picksOnly = false,
    this.lines = false,
  });

  final SpaceGate gate;
  final bool isOwner;

  /// The question in front of this person. Null when there have been enough for
  /// now.
  final SpaceQuestion? question;

  /// Answered by this person and not to be seen together yet, newest first.
  final List<(SpaceQuestion, SpacePick, String)> saved;
  final List<OpenedAnswers> opened;
  final List<PlanView> plans;

  /// Owner: what they asked for today. Partner: what they were asked.
  final List<AskView> asks;

  /// This person's own choice.
  final bool picksOnly;

  /// A line can be added to a pick. Off as soon as either person wants picks
  /// only.
  final bool lines;

  bool get isOpen => gate == SpaceGate.open;

  /// [reachable]: the link works, and nothing says the owner has withdrawn.
  /// The other phone cannot tell the reasons apart, and neither can this.
  static SpaceView of(
    SpaceState? state, {
    required String linkId,
    required bool isOwner,
    required DateTime today,
    required bool reachable,
    bool paused = false,
    bool held = false,
  }) {
    final mine = state?.mine ?? const SpaceHalf();
    final theirs = state?.theirs;
    SpaceView shut(SpaceGate gate) =>
        SpaceView._(gate: gate, isOwner: isOwner, picksOnly: mine.picksOnly);
    if (state == null || !mine.on) return shut(SpaceGate.off);
    if (isOwner && held) return shut(SpaceGate.held);
    if (isOwner && paused) return shut(SpaceGate.paused);
    if (!reachable || theirs == null || !theirs.on) {
      return shut(SpaceGate.closed);
    }
    if (theirs.needs > SpaceHalf.version) return shut(SpaceGate.update);

    final lines = !mine.picksOnly && !theirs.picksOnly;
    final hers = {for (final a in theirs.answers) a.question: a};
    final saved = <(SpaceQuestion, SpacePick, String)>[];
    final opened = <OpenedAnswers>[];
    // In the order this person answered, never in the other's.
    for (final a in mine.answers.reversed) {
      final q = questionById(a.question)!;
      final other = hers[a.question];
      ({SpacePick pick, String line}) side(SpaceAnswer a) =>
          (pick: spacePicks[a.pick]!, line: lines ? a.line : '');
      if (other == null) {
        saved.add((q, side(a).pick, side(a).line));
      } else {
        opened.add(OpenedAnswers(q, side(a), side(other)));
      }
    }
    final day = calendarDay(today);
    final plans =
        [
          for (final (p, own) in _plans(state))
            if (!_isPast(state._dayOf(p, own), day) &&
                // Picks only is kept here too, whatever the other phone sends.
                (own || !mine.picksOnly || p.idea != ownPlanIdea))
              _plan(state, p, own),
        ]..sort((a, b) {
          // By day, plans without one last; then by id, so both phones agree.
          final byDay = switch ((a.day, b.day)) {
            (null, null) => 0,
            (null, _) => 1,
            (_, null) => -1,
            (final x?, final y?) => x.compareTo(y),
          };
          return byDay != 0 ? byDay : a.id.compareTo(b.id);
        });
    return SpaceView._(
      gate: SpaceGate.open,
      isOwner: isOwner,
      question: _question(state, linkId, day),
      saved: saved,
      opened: opened,
      plans: plans,
      asks: isOwner
          ? [
              for (final a in mine.asks)
                if (a.day == day)
                  AskView(a.id, a.wish, theirs.replies[a.id]?.$1),
            ]
          : [
              for (final a in theirs.asks)
                if (a.day == day) AskView(a.id, a.wish, mine.replies[a.id]?.$1),
            ],
      picksOnly: mine.picksOnly,
      lines: lines,
    );
  }

  /// From this person's own moves and the calendar alone, plus skips of the
  /// other person that were known before the last move.
  static SpaceQuestion? _question(SpaceState s, String linkId, DateTime today) {
    final round = spaceRound(today);
    final given = s.mine.answers.where((a) => s.asked[a.question] == round);
    if (given.length >= SpaceLimits.answersPerRound) return null;
    final order = questionOrder(linkId, min(questionBank, s.theirs!.bank));
    final now = '$round.${s.moves}';
    for (var i = 0; i < order.length; i++) {
      final q = order[(round + i) % order.length];
      if (s.asked.containsKey(q.id)) continue;
      final heard = s.passed[q.id];
      if (heard != null && heard != now) continue;
      return q;
    }
    return null;
  }

  static PlanView _plan(SpaceState s, SpacePlan p, bool own) {
    final day = s._dayDetails(p, own);
    PlanAnswer? said(PlanMark? mark) =>
        mark != null && mark.answerStamp > day.stamp ? mark.answer : null;
    return PlanView(
      id: p.id,
      symbol: planIdeas[p.idea]?.symbol ?? ownPlanSymbol,
      title: p.words.isNotEmpty ? p.words : planIdeas[p.idea]!.label,
      day: day.day,
      ownIdea: own,
      fromThem: !day.byMe,
      mine: said(s.mine.marks[p.id]),
      theirs: said(s.theirs?.marks[p.id]),
    );
  }

  List<Object?> get _facts => [
    gate.name,
    isOwner,
    picksOnly,
    lines,
    question?.id,
    for (final (q, pick, line) in saved) ['saved', q.id, pick.label, line],
    for (final o in opened)
      [
        'opened',
        o.question.id,
        o.mine.pick.label,
        o.mine.line,
        o.theirs.pick.label,
        o.theirs.line,
      ],
    for (final p in plans) p._facts,
    for (final a in asks) [a.id, a.wish.name, a.reply?.name],
  ];

  /// Everything in it, for comparing and for tests that look for leaks.
  String describe() => jsonEncode(_facts);

  // Equal views mean the screen does not even rebuild, so there is nothing to
  // notice when something arrives that is not to be seen yet.
  @override
  bool operator ==(Object other) =>
      other is SpaceView && other.describe() == describe();
  @override
  int get hashCode => describe().hashCode;
}
