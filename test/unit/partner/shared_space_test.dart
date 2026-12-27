// The rules of the shared space, without a server: two phones that hand each
// other their half, as the encrypted messages do.
import 'dart:convert';
import 'dart:math';

import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/shared_space.dart';
import 'package:cyclecare/features/partner/domain/space_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

const _link = 'link-1';
final _start = DateTime(2026, 12, 28);

class _Phone {
  _Phone({required this.isOwner});
  final bool isOwner;
  SpaceState state = const SpaceState();
  DateTime today = _start;

  void edit(SpaceState Function(SpaceState s) change) => state = change(state);

  /// As the sync does it: old things go first, and it crosses as JSON.
  Map<String, dynamic> send() {
    state = state.settled(today);
    final wire = jsonEncode(state.mine.toJson());
    state = state.sent(state.mine.stamp, today);
    return jsonDecode(wire) as Map<String, dynamic>;
  }

  void take(Map<String, dynamic> half) => state = state.receive(half, today);

  SpaceView get view => SpaceView.of(
    state,
    linkId: _link,
    isOwner: isOwner,
    today: today,
    reachable: true,
  );

  /// What storage would give back after a restart.
  void restart() => state = SpaceState.fromJson(
    jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>,
  );
}

void main() {
  late _Phone asha;
  late _Phone sam;

  setUp(() {
    asha = _Phone(isOwner: true);
    sam = _Phone(isOwner: false);
  });

  /// Until neither has anything left to say. It must come to an end.
  void sync() {
    for (var i = 0; i < 6; i++) {
      final a = asha.state.needsSending(asha.today);
      final b = sam.state.needsSending(sam.today);
      if (!a && !b) return;
      if (a) sam.take(asha.send());
      if (b) asha.take(sam.send());
    }
    fail('the two phones keep answering each other');
  }

  void open() {
    asha.edit((s) => s.turnedOn());
    sam.edit((s) => s.turnedOn());
    sync();
    expect(asha.view.gate, SpaceGate.open);
    expect(sam.view.gate, SpaceGate.open);
  }

  void later(int days) {
    asha.today = DateTime(
      asha.today.year,
      asha.today.month,
      asha.today.day + days,
    );
    sam.today = asha.today;
  }

  /// What must look the same from both sides: plans, their days and answers,
  /// opened pairs, requests.
  String shared(_Phone p) => jsonEncode([
    for (final plan in p.view.plans)
      [
        plan.id,
        plan.title,
        plan.day == null ? null : spaceDay(plan.day!),
        plan.ownIdea == p.isOwner ? 'asha' : 'sam',
        plan.fromThem == p.isOwner ? 'sam last' : 'asha last',
        (p.isOwner ? plan.mine : plan.theirs)?.name,
        (p.isOwner ? plan.theirs : plan.mine)?.name,
        plan.agreed,
      ],
    [
      for (final o in p.view.opened)
        [
          o.question.id,
          '${p.isOwner ? o.mine : o.theirs}',
          '${p.isOwner ? o.theirs : o.mine}',
        ].join(' '),
    ]..sort(),
    for (final a in p.view.asks) [a.id, a.wish.name, a.reply?.name],
  ]);

  PlanView only(_Phone p) => p.view.plans.single;

  group('turning on', () {
    test('off on both sides, and nothing to send before a choice', () {
      expect(asha.view.gate, SpaceGate.off);
      expect(asha.state.needsSending(_start), isFalse);
      asha.edit((s) => s.turnedOn());
      expect(asha.view.gate, SpaceGate.closed);
      expect(asha.state.needsSending(_start), isTrue);
      sam.take(asha.send());
      expect(
        sam.view.gate,
        SpaceGate.off,
        reason: 'neither turns the other on',
      );
      sam.edit((s) => s.turnedOn());
      expect(sam.view.gate, SpaceGate.open);
      asha.take(sam.send());
      expect(asha.view.gate, SpaceGate.open);
    });

    test('every cause on the other side looks the same', () {
      open();
      sam.edit((s) => s.plannedNew('walk', '', null));
      asha.edit(
        (s) => s.answered(
          asha.view.question!.id,
          asha.view.question!.picks.first,
          '',
          _start,
        ),
      );
      sync();
      SpaceView at({bool reachable = true}) => SpaceView.of(
        sam.state,
        linkId: _link,
        isOwner: false,
        today: _start,
        reachable: reachable,
      );
      final paused = at(reachable: false);
      asha.edit((s) => s.turnedOff());
      sync();
      final off = at();
      sam.edit((s) => s.emptied());
      final ended = at(reachable: false);
      expect(paused, off);
      expect(paused, ended);
      expect(paused.gate, SpaceGate.closed);
    });

    test(
      'the owner is told of their own pause and hold, and nothing shows',
      () {
        open();
        asha.edit((s) => s.plannedNew('walk', '', null));
        for (final (paused, held, gate) in [
          (true, false, SpaceGate.paused),
          (false, true, SpaceGate.held),
          (true, true, SpaceGate.held),
        ]) {
          final view = SpaceView.of(
            asha.state,
            linkId: _link,
            isOwner: true,
            today: _start,
            reachable: true,
            paused: paused,
            held: held,
          );
          expect(view.gate, gate);
          expect(view.plans, isEmpty);
        }
      },
    );

    test('off takes everything off both phones', () {
      open();
      final q = asha.view.question!;
      asha.edit((s) => s.answered(q.id, q.picks[0], 'ashaline', _start));
      sam.edit((s) => s.answered(q.id, q.picks[1], 'samline', _start));
      sam.edit((s) => s.plannedNew(ownPlanIdea, 'samplan', null));
      sync();
      expect(jsonEncode(asha.state.toJson()), contains('samline'));
      asha.edit((s) => s.turnedOff());
      expect(jsonEncode(asha.state.toJson()), isNot(matches('ashaline|sam')));
      sync();
      expect(
        jsonEncode(sam.state.toJson()),
        isNot(matches('asha|samline|samplan')),
      );
      // On again is a fresh start.
      asha.edit((s) => s.turnedOn());
      sync();
      expect(asha.view.gate, SpaceGate.open);
      expect(asha.view.plans, isEmpty);
      expect(sam.view.opened, isEmpty);
    });

    test('off and on again before the other phone looked clears it too', () {
      open();
      sam.edit((s) => s.plannedNew('walk', '', null));
      sync();
      asha.edit((s) => s.turnedOff());
      asha.edit((s) => s.turnedOn());
      sync();
      expect(sam.view.plans, isEmpty);
      expect(asha.view.plans, isEmpty);
    });
  });

  group('answers', () {
    test('both see both, only once there are two', () {
      open();
      final q = asha.view.question!;
      expect(sam.view.question!.id, q.id, reason: 'the same question');
      asha.edit((s) => s.answered(q.id, q.picks[0], 'with honey', _start));
      expect(asha.view.saved.single.$1.id, q.id);
      sync();
      expect(sam.view.saved, isEmpty);
      expect(sam.view.opened, isEmpty);
      expect(sam.view.question!.id, q.id);
      sam.edit((s) => s.answered(q.id, q.picks[1], '', _start));
      final pair = sam.view.opened.single;
      expect(pair.theirs.pick, spacePicks[q.picks[0]]);
      expect(pair.theirs.line, 'with honey');
      sync();
      expect(asha.view.opened.single.theirs.pick, spacePicks[q.picks[1]]);
      expect(asha.view.saved, isEmpty);
    });

    test('taking one back takes it off both phones', () {
      open();
      final q = asha.view.question!;
      asha.edit((s) => s.answered(q.id, q.picks[0], 'private thing', _start));
      sam.edit((s) => s.answered(q.id, q.picks[1], '', _start));
      sync();
      asha.edit((s) => s.tookBack(q.id));
      expect(asha.view.opened, isEmpty);
      sync();
      expect(jsonEncode(sam.state.toJson()), isNot(contains('private thing')));
      expect(sam.view.opened, isEmpty);
      expect(sam.view.saved.single.$1.id, q.id, reason: 'one’s own stays');
      expect(asha.view.question!.id, isNot(q.id));
    });

    test('a round has a few questions, whatever the other person does', () {
      open();
      for (var i = 0; i < SpaceLimits.answersPerRound; i++) {
        final q = asha.view.question!;
        asha.edit((s) => s.answered(q.id, q.picks[0], '', asha.today));
      }
      expect(asha.view.question, isNull);
      later(roundDays);
      expect(asha.view.question, isNotNull);
    });

    test('a question nobody answers makes room by itself, on both phones', () {
      open();
      final seen = <String>{};
      for (var i = 0; i < spaceQuestions.length; i++) {
        expect(asha.view.question!.id, sam.view.question!.id);
        seen.add(asha.view.question!.id);
        later(roundDays);
      }
      expect(seen, hasLength(spaceQuestions.length));
    });

    test('answers leave both phones after a while', () {
      open();
      final q = asha.view.question!;
      asha.edit((s) => s.answered(q.id, q.picks[0], 'old words', _start));
      sam.edit((s) => s.answered(q.id, q.picks[1], '', _start));
      sync();
      later(roundDays * 3);
      asha.edit((s) => s.settled(asha.today));
      sync();
      for (final p in [asha, sam]) {
        expect(jsonEncode(p.state.toJson()), isNot(contains('old words')));
        expect(p.view.opened, isEmpty);
        expect(p.view.question!.id, isNot(q.id));
      }
    });

    test('picks only, chosen by either, ends typed lines both ways', () {
      open();
      final q = asha.view.question!;
      asha.edit((s) => s.answered(q.id, q.picks[0], 'typed', _start));
      sam.edit((s) => s.answered(q.id, q.picks[1], 'too', _start));
      sam.edit((s) => s.withPicksOnly(true));
      sync();
      for (final p in [asha, sam]) {
        expect(p.view.lines, isFalse);
        expect(p.view.opened.single.mine.line, isEmpty);
        expect(p.view.opened.single.theirs.line, isEmpty);
        final next = p.view.question!;
        p.edit((s) => s.answered(next.id, next.picks[0], 'again', _start));
        p.edit((s) => s.plannedNew(ownPlanIdea, 'typed plan', null));
        expect(jsonEncode(p.state.mine.toJson()), isNot(contains('again')));
        expect(p.state.mine.plans, isEmpty);
      }
      expect(asha.view.picksOnly, isFalse, reason: 'only one’s own choice');
    });

    test('picks only holds against a phone that sends lines anyway', () {
      open();
      sam.edit((s) => s.withPicksOnly(true));
      final half = asha.state.plannedNew(ownPlanIdea, 'typed plan', null).mine;
      sam.take({...half.toJson(), 's': half.stamp + 5}.cast());
      expect(sam.view.plans, isEmpty);
    });
  });

  group('the other person’s answer while mine is missing', () {
    test('its arrival changes nothing that can be seen', () {
      open();
      final before = sam.view;
      final q = asha.view.question!;
      asha.edit((s) => s.answered(q.id, q.picks[2], 'secret words', _start));
      sam.take(asha.send());
      expect(sam.view, before);
      expect(sam.view.describe(), before.describe());
      expect(sam.view.describe(), isNot(contains('secret')));
    });

    test('nor does a skip, until this person moves on by themselves', () {
      open();
      final before = sam.view;
      final first = sam.view.question!.id;
      asha.edit((s) => s.skipped(first, _start));
      final second = asha.view.question!.id;
      asha.edit((s) => s.skipped(second, _start));
      sam.take(asha.send());
      expect(sam.view, before);
      sam.restart();
      expect(sam.view, before);
      // Then it is simply not asked, instead of answered for nobody.
      sam.edit((s) => s.skipped(first, _start));
      expect(sam.view.question!.id, isNot(second));
      // Hearing of it once more does not bring it up again.
      final after = sam.view;
      asha.edit(
        (s) => s.answered(
          asha.view.question!.id,
          asha.view.question!.picks[0],
          '',
          _start,
        ),
      );
      sam.take(asha.send());
      expect(sam.view, after);
    });

    test('for any state at all, the view is the same without it', () {
      final random = Random(7);
      for (var round = 0; round < 300; round++) {
        asha = _Phone(isOwner: true);
        sam = _Phone(isOwner: false);
        open();
        _scramble(random, asha, sam, sync, later, steps: 14);
        for (final p in [asha, sam]) {
          final own = {for (final a in p.state.mine.answers) a.question};
          final theirs = p.state.theirsAsReceived!;
          final without = SpaceState.fromJson({
            ...jsonDecode(jsonEncode(p.state.toJson())) as Map<String, dynamic>,
            'theirs': {
              ...theirs,
              'an': [
                for (final a in theirs['an'] as List? ?? const [])
                  if (own.contains((a as List)[0])) a,
              ],
            },
          });
          expect(
            SpaceView.of(
              without,
              linkId: _link,
              isOwner: p.isOwner,
              today: p.today,
              reachable: true,
            ).describe(),
            p.view.describe(),
          );
        }
      }
    });

    test('and nothing in a view says when anything was done', () {
      open();
      final q = asha.view.question!;
      asha.edit((s) => s.answered(q.id, q.picks[0], '', _start));
      sam.edit((s) => s.answered(q.id, q.picks[0], '', _start));
      asha.edit((s) => s.plannedNew('walk', '', DateTime(2027, 1, 9)));
      sync();
      // Only the day of the plan is a date, and there are no numbers of any
      // counter.
      final text = sam.view.describe().replaceAll(RegExp('"[a-z0-9]{8}"'), '');
      expect(
        RegExp(r'\d{3,}').allMatches(
          text.replaceAll('2027-01-09', '').replaceAll(RegExp(r'q\d{3}'), ''),
        ),
        isEmpty,
      );
    });
  });

  group('plans', () {
    test('two made offline are both there', () {
      open();
      asha.edit((s) => s.plannedNew('walk', '', null));
      sam.edit((s) => s.plannedNew(ownPlanIdea, 'Fix the blue bike', null));
      sync();
      expect(asha.view.plans, hasLength(2));
      expect(shared(asha), shared(sam));
    });

    test('an answer, without a reason, and a new day asks again', () {
      open();
      final friday = DateTime(2027, 1, 1);
      asha.edit((s) => s.plannedNew('picnic', '', friday));
      sync();
      expect(only(sam).fromThem, isTrue);
      expect(only(sam).mine, isNull);
      expect(only(sam).agreed, isFalse);
      sam.edit((s) => s.answeredPlan(only(sam).id, PlanAnswer.another));
      sync();
      expect(only(asha).theirs, PlanAnswer.another);
      expect(only(asha).agreed, isFalse);
      final sunday = DateTime(2027, 1, 3);
      sam.edit((s) => s.movedPlan(only(sam).id, sunday));
      sync();
      expect(only(asha).day, sunday);
      expect(only(asha).fromThem, isTrue);
      expect(only(asha).theirs, isNull, reason: 'naming a day is a yes to it');
      asha.edit((s) => s.answeredPlan(only(asha).id, PlanAnswer.yes));
      expect(only(asha).agreed, isTrue);
      sync();
      expect(only(sam).agreed, isTrue);
      expect(shared(asha), shared(sam));
    });

    test('two days at the same moment: the same one stands on both', () {
      open();
      asha.edit((s) => s.plannedNew('picnic', '', null));
      sync();
      final id = only(asha).id;
      asha.edit((s) => s.movedPlan(id, DateTime(2027, 1, 1)));
      sam.edit((s) => s.movedPlan(id, DateTime(2027, 1, 2)));
      sync();
      expect(only(asha).day, DateTime(2027, 1, 1), reason: 'its writer’s');
      expect(shared(asha), shared(sam));
      // The later one of two offline changes, by count.
      sam.edit((s) => s.answeredPlan(id, PlanAnswer.no));
      sam.edit((s) => s.movedPlan(id, DateTime(2027, 1, 2)));
      asha.edit((s) => s.movedPlan(id, DateTime(2027, 1, 3)));
      sync();
      expect(only(asha).day, DateTime(2027, 1, 2));
      expect(shared(asha), shared(sam));
    });

    test('an answer to the old day does not count for the new one', () {
      open();
      asha.edit((s) => s.plannedNew('picnic', '', DateTime(2027, 1, 1)));
      sync();
      final id = only(asha).id;
      sam.edit((s) => s.answeredPlan(id, PlanAnswer.yes));
      asha.edit((s) => s.movedPlan(id, DateTime(2027, 1, 5)));
      sync();
      expect(only(asha).day, DateTime(2027, 1, 5));
      expect(only(asha).agreed, isFalse);
      expect(shared(asha), shared(sam));
    });

    for (final byWriter in [true, false]) {
      test('removed by ${byWriter ? 'its writer' : 'the other person'}: gone '
          'from both phones, and it stays gone', () {
        open();
        asha.edit((s) => s.plannedNew(ownPlanIdea, 'zebra crossing', null));
        sync();
        final id = only(asha).id;
        sam.edit((s) => s.answeredPlan(id, PlanAnswer.yes));
        sync();
        final (by, other) = byWriter ? (asha, sam) : (sam, asha);
        by.edit((s) => s.removedPlan(id));
        expect(by.view.plans, isEmpty, reason: 'here at once');
        // The other person is offline and still busy with it.
        other.edit((s) => s.answeredPlan(id, PlanAnswer.another));
        other.edit((s) => s.movedPlan(id, DateTime(2027, 1, 9)));
        sync();
        for (final p in [asha, sam]) {
          expect(p.view.plans, isEmpty);
          expect(jsonEncode(p.state.toJson()), isNot(contains('zebra')));
          expect(jsonEncode(p.state.toJson()), isNot(contains(id)));
        }
        // Another change on either side does not bring it back.
        asha.edit((s) => s.plannedNew('walk', '', null));
        sam.edit((s) => s.plannedNew('film', '', null));
        sync();
        expect(
          asha.view.plans.map((p) => p.title),
          isNot(contains('zebra crossing')),
        );
        expect(shared(asha), shared(sam));
      });
    }

    test('both remove it at once', () {
      open();
      asha.edit((s) => s.plannedNew('walk', '', null));
      sync();
      final id = only(asha).id;
      asha.edit((s) => s.removedPlan(id));
      sam.edit((s) => s.removedPlan(id));
      sync();
      expect(asha.view.plans, isEmpty);
      expect(jsonEncode(sam.state.toJson()), isNot(contains(id)));
    });

    test('a day that is over takes its plan along', () {
      open();
      asha.edit((s) => s.plannedNew('walk', '', DateTime(2026, 12, 30)));
      sync();
      later(2);
      expect(asha.view.plans, hasLength(1), reason: 'the day itself');
      later(1);
      expect(sam.view.plans, isEmpty);
      asha.edit((s) => s.settled(asha.today));
      sync();
      expect(sam.state.theirs!.plans, isEmpty);
    });
  });

  group('requests', () {
    test('go one way, get one of two replies, and are gone at midnight', () {
      open();
      asha.edit((s) => s.askedFor(HelpIdea.rest, _start));
      sync();
      final ask = sam.view.asks.single;
      expect(ask.wish, HelpIdea.rest);
      sam.edit((s) => s.replied(ask.id, AskReply.notToday));
      sync();
      expect(asha.view.asks.single.reply, AskReply.notToday);
      // One on the partner's side never becomes a demand here.
      sam.edit((s) => s.askedFor(HelpIdea.hug, _start));
      sync();
      expect(asha.view.asks.single.wish, HelpIdea.rest);
      later(1);
      expect(asha.view.asks, isEmpty);
      expect(sam.view.asks, isEmpty);
      asha.edit((s) => s.settled(asha.today));
      sync();
      expect(jsonEncode(sam.state.theirsAsReceived), isNot(contains('rest')));
      expect(sam.state.mine.replies, isEmpty);
    });

    test('three at once, six in a day, and one can be taken off', () {
      open();
      for (final w in [HelpIdea.rest, HelpIdea.food, HelpIdea.walk]) {
        asha.edit((s) => s.askedFor(w, _start));
      }
      expect(
        () => asha.edit((s) => s.askedFor(HelpIdea.hug, _start)),
        throwsA(isA<SpaceRefusal>()),
      );
      for (final w in [HelpIdea.hug, HelpIdea.sleep, HelpIdea.listen]) {
        asha.edit((s) => s.unasked(asha.view.asks.first.id));
        asha.edit((s) => s.askedFor(w, _start));
      }
      asha.edit((s) => s.unasked(asha.view.asks.first.id));
      asha.restart();
      expect(
        () => asha.edit((s) => s.askedFor(HelpIdea.heat, _start)),
        throwsA(isA<SpaceRefusal>()),
      );
      later(1);
      asha.edit((s) => s.askedFor(HelpIdea.heat, asha.today));
      expect(asha.view.asks.single.wish, HelpIdea.heat);
    });
  });

  group('two phones', () {
    test('see the same after any edits in any order of syncing', () {
      final random = Random(2026);
      for (var round = 0; round < 400; round++) {
        asha = _Phone(isOwner: true);
        sam = _Phone(isOwner: false);
        open();
        _scramble(random, asha, sam, sync, later);
        sync();
        expect(shared(asha), shared(sam), reason: 'round $round');
      }
    });

    test('the same half twice, or an older one, changes nothing', () {
      open();
      asha.edit((s) => s.plannedNew('walk', '', null));
      final old = asha.send();
      sam.take(old);
      final after = jsonEncode(sam.state.toJson());
      sam.take(old);
      expect(jsonEncode(sam.state.toJson()), after);
      asha.edit((s) => s.plannedNew('film', '', null));
      sam.take(asha.send());
      sam.take(old);
      expect(sam.view.plans, hasLength(2));
    });

    test('say it again before the server forgets', () {
      open();
      expect(asha.state.needsSending(asha.today), isFalse);
      later(20);
      expect(
        asha.state.needsSending(asha.today),
        isFalse,
        reason: 'nothing in it',
      );
      asha.edit((s) => s.plannedNew('walk', '', null));
      sync();
      later(14);
      expect(asha.state.needsSending(asha.today), isTrue);
    });
  });

  group('what arrives is not trusted', () {
    test('odd shapes, unknown ids and long or tricky text', () {
      open();
      final q = spaceQuestions.first;
      final half = SpaceHalf.fromJson({
        's': 50,
        'on': 1,
        'an': [
          [q.id, q.picks[0], 'a\u202Eb\u0000c\n${'x' * 400}', 9],
          [q.id],
          ['q999', 'x', '', 1],
          [spaceQuestions[1].id, 'nope', '', 1],
          'text',
        ],
        'pl': [
          ['../etc', 'walk', '', '', 1],
          ['good1', 'walk', 'smuggled words', '2027-13-45', 99999],
          ['good2', 'unknown', 'x', '', 1],
          for (var i = 0; i < 60; i++) ['p$i', 'walk', '', '', 1],
        ],
        'mk': {
          'good1': {
            'r': ['maybe', 1],
          },
          'x y': {},
          'z': 4,
        },
        'rq': [
          ['r1', 'kiss', '2026-12-28', 1],
          ['r2', 'hug', 'today', 1],
        ],
        'rp': {
          'r1': ['sure', 1],
        },
        'rm': 'all',
      });
      expect(half.answers.single.line, startsWith('abc xxx'));
      expect(half.answers.single.line.runes, hasLength(SpaceLimits.line));
      expect(half.plans.length, lessThanOrEqualTo(SpaceLimits.plans));
      expect(half.plans.first.id, 'good1');
      expect(half.plans.first.stamp, 50, reason: 'not newer than its half');
      expect(half.marks, isEmpty);
      expect(half.asks, isEmpty);
      expect(half.replies, isEmpty);
      expect(half.removed, isEmpty);
    });

    test('noise never throws', () {
      final random = Random(3);
      Object? noise(int depth) => switch (random.nextInt(depth > 3 ? 5 : 7)) {
        0 => null,
        1 => random.nextInt(1 << 30) - 5,
        2 => random.nextDouble() * 1e300,
        3 => [
          'q001',
          'walk',
          'on_it',
          '2026-12-28',
          '\uD800',
        ][random.nextInt(5)],
        4 => random.nextBool(),
        5 => [for (var i = 0; i < random.nextInt(6); i++) noise(depth + 1)],
        _ => {
          for (var i = 0; i < random.nextInt(5); i++) 'k$i': noise(depth + 1),
        },
      };
      open();
      for (var i = 0; i < 3000; i++) {
        final half = {
          for (final k in [
            'v',
            'mv',
            'b',
            'on',
            'e',
            's',
            'po',
            'an',
            'sk',
            'pl',
            'mk',
            'rq',
            'rp',
            'rm',
          ])
            k: random.nextInt(3) == 0
                ? noise(0)
                : [
                    noise(0),
                    {'r001': noise(1), 'p1': noise(1)},
                    5,
                  ][random.nextInt(3)],
        };
        sam.state.receive(half, _start).settled(_start);
        SpaceView.of(
          sam.state.receive({...half, 'on': 1, 's': 9999 + i, 'mv': 1}, _start),
          linkId: _link,
          isOwner: false,
          today: _start,
          reachable: true,
        );
      }
    });

    test('a number far ahead is refused', () {
      open();
      final before = sam.view;
      sam.take({
        ...asha.state.mine.toJson(),
        'pl': [
          ['p1', 'walk', '', '', 1],
        ],
        's': 1 << 40,
      });
      expect(sam.view, before);
    });

    test('a half for a later reader says so, and its new keys are kept', () {
      open();
      final half = {
        ...asha.state.mine.toJson(),
        's': 99,
        'mv': 2,
        'zz': 'later',
      };
      sam.take(half.cast());
      expect(sam.view.gate, SpaceGate.update);
      sam.restart();
      expect(sam.state.theirsAsReceived!['zz'], 'later');
    });
  });

  test('a full space refuses, and drops nothing by itself', () {
    open();
    // Wide letters: 60 of them are 180 bytes.
    for (var i = 0; i < SpaceLimits.plans; i++) {
      asha.edit((s) => s.plannedNew(ownPlanIdea, '本' * 60, null));
    }
    expect(
      () => asha.edit((s) => s.plannedNew('walk', '', null)),
      throwsA(isA<SpaceRefusal>()),
    );
    var refused = false;
    for (var i = 0; i < 30 && !refused; i++) {
      final q = asha.view.question;
      if (q == null) {
        later(roundDays);
        continue;
      }
      try {
        asha.edit((s) => s.answered(q.id, q.picks[0], '本' * 200, asha.today));
      } on SpaceRefusal {
        refused = true;
      }
      expect(
        utf8.encode(jsonEncode(asha.state.mine.toJson())).length,
        lessThanOrEqualTo(SpaceLimits.bytes),
      );
    }
    expect(asha.view.plans, hasLength(SpaceLimits.plans));
  });

  test('lines keep other scripts whole and lose only what is not text', () {
    expect(cleanLine('  शुक्रवार को ठीक है\n ', 140), 'शुक्रवार को ठीक है');
    expect(cleanLine('क्\u200Dष', 140), 'क्\u200Dष', reason: 'joiners stay');
    expect(cleanLine('a\u2066b\u2069\u200F', 140), 'ab');
    expect(cleanLine('  ', 140), '');
  });
}

/// Random things two people do, with random syncs in between, one way or both.
void _scramble(
  Random random,
  _Phone asha,
  _Phone sam,
  void Function() sync,
  void Function(int days) later, {
  int steps = 25,
}) {
  DateTime? day() => random.nextInt(3) == 0
      ? null
      : DateTime(
          asha.today.year,
          asha.today.month,
          asha.today.day + random.nextInt(9),
        );
  for (var i = 0; i < steps; i++) {
    final p = random.nextBool() ? asha : sam;
    final view = p.view;
    final plan = view.plans.isEmpty
        ? null
        : view.plans[random.nextInt(view.plans.length)].id;
    p.edit((s) {
      try {
        switch (random.nextInt(12)) {
          case 0 || 1 when view.question != null:
            final q = view.question!;
            return s.answered(q.id, q.picks[random.nextInt(4)], 'l$i', p.today);
          case 2 when view.question != null:
            return s.skipped(view.question!.id, p.today);
          case 3 when view.opened.isNotEmpty:
            return s.tookBack(view.opened.first.question.id);
          case 4 || 5:
            return s.plannedNew('walk', '', day());
          case 6 when plan != null:
            return s.answeredPlan(plan, PlanAnswer.values[random.nextInt(3)]);
          case 7 when plan != null:
            return s.movedPlan(plan, day());
          case 8 when plan != null:
            return s.removedPlan(plan);
          case 9 when p.isOwner:
            return s.askedFor(HelpIdea.values[random.nextInt(10)], p.today);
          case 10 when !p.isOwner && view.asks.isNotEmpty:
            return s.replied(
              view.asks.first.id,
              AskReply.values[random.nextInt(2)],
            );
          default:
            return s;
        }
      } on SpaceRefusal {
        return s;
      }
    });
    switch (random.nextInt(8)) {
      case 0:
        sam.take(asha.send());
      case 1:
        asha.take(sam.send());
      case 2:
        sync();
      case 3 when random.nextInt(4) == 0:
        later(random.nextInt(5));
      case 4:
        p.restart();
      default:
        break;
    }
  }
}
