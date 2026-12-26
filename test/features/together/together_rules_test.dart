import 'dart:math';

import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/data/evening_cards.dart';
import 'package:cyclecare/features/together/data/evening_ideas.dart';
import 'package:cyclecare/features/together/domain/deck_run.dart';
import 'package:cyclecare/features/together/domain/evening.dart';
import 'package:cyclecare/features/together/domain/evening_idea.dart';
import 'package:cyclecare/features/together/domain/guess_round.dart';
import 'package:cyclecare/features/together/domain/pass_game.dart';
import 'package:cyclecare/features/together/domain/together_card.dart';
import 'package:cyclecare/features/together/domain/together_records.dart';
import 'package:cyclecare/features/together/presentation/plans_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('an evening', () {
    EveningDealer dealer([int dice = 1]) => EveningDealer(
      cards: eveningCards,
      decks: deckCards,
      random: Random(dice),
    );

    test(
      'has three, four or six cards, mixed, never two of a kind in a row',
      () {
        for (var dice = 0; dice < 12; dice++) {
          for (final length in EveningLength.values) {
            for (final feel in EveningFeel.values) {
              final hand = dealer(dice).deal(length, feel);
              expect(hand, hasLength(length.cards));
              expect({
                for (final card in hand) card.id,
              }, hasLength(hand.length));
              expect(
                {for (final card in hand) card.kind}.length,
                greaterThanOrEqualTo(3),
                reason: '$length $feel',
              );
              for (var i = 1; i < hand.length; i++) {
                expect(hand[i].kind, isNot(hand[i - 1].kind));
              }
              for (final card in hand) {
                expect(card.feels, contains(feel));
              }
            }
          }
        }
      },
    );

    test('a second one starts with other cards', () {
      final one = dealer();
      final first = one.deal(EveningLength.forty, EveningFeel.laugh);
      final second = one.deal(EveningLength.forty, EveningFeel.laugh);
      expect({
        for (final card in [...first, ...second]) card.id,
      }, hasLength(12));
    });

    test('keeps dealing after everything has been dealt', () {
      final one = dealer();
      for (var i = 0; i < 60; i++) {
        expect(one.deal(EveningLength.forty, EveningFeel.quiet), hasLength(6));
      }
    });

    test('a skipped card makes room for another one, never the same', () {
      final one = dealer();
      final hand = one.deal(EveningLength.twenty, EveningFeel.talk);
      final skipped = <String>{};
      for (var i = 0; i < 200; i++) {
        skipped.add(hand[1].id);
        final other = one.instead(hand, 1, EveningFeel.talk);
        if (other == null) break;
        expect(skipped, isNot(contains(other.id)));
        hand[1] = other;
      }
      expect(one.instead(hand, 1, EveningFeel.talk), isNull);
    });
  });

  group('a deck', () {
    const cards = [
      DeckCard('a', 'A'),
      DeckCard('b', 'B'),
      DeckCard('c', 'C'),
      DeckCard('d', 'D'),
    ];
    DeckRun run([List<String> seen = const []]) =>
        DeckRun(cards: cards, seen: seen, random: Random(3));

    test('shows no card twice before it is finished', () {
      final deck = run();
      final shown = <String>[];
      while (!deck.finished) {
        shown.add(deck.current!.id);
        deck.next();
      }
      expect(shown.toSet(), {'a', 'b', 'c', 'd'});
      expect(shown, hasLength(4));
      expect(deck.seen.toSet(), shown.toSet());
      deck.restart();
      expect(deck.finished, isFalse);
      expect(deck.seen, isEmpty);
    });

    test('carries on where it was, whatever else the store holds', () {
      final deck = run(['a', 'c', 'gone']);
      expect(deck.seen.toSet(), {'a', 'c'});
      expect({deck.current!.id, deck.after!.id}, {'b', 'd'});
    });

    test('shuffling brings another card up and forgets nothing', () {
      final deck = run(['a']);
      for (var i = 0; i < 20; i++) {
        final top = deck.current!.id;
        deck.shuffle();
        expect(deck.current!.id, isNot(top));
        expect(deck.current!.id, isNot('a'));
      }
    });

    test('a card of their own comes up next and can be taken out', () {
      final deck = run()..add(const DeckCard('own', 'Ours', own: true));
      expect(deck.current!.id, 'own');
      deck.remove('own');
      expect(deck.current!.id, isNot('own'));
    });
  });

  group('passing the phone', () {
    test('shows neither answer until both are in', () {
      final game = PassGame<String>();
      expect(game.answers, isNull);
      game.answer('sea');
      expect(game.stage, PassStage.cover);
      expect(game.answers, isNull);
      // Nothing can be answered on the cover.
      game.answer('forest');
      expect(game.stage, PassStage.cover);
      game.uncover();
      expect(game.stage, PassStage.second);
      expect(game.answers, isNull);
      game.answer('hills');
      expect(game.answers, (first: 'sea', second: 'hills'));
      game.again();
      expect(game.stage, PassStage.first);
      expect(game.answers, isNull);
    });
  });

  group('guessing', () {
    test('one picture, two with Both, or none', () {
      var choice = const GuessChoice();
      expect(choice.complete, isFalse);
      choice = choice.tap(1);
      expect(choice.answer, GuessAnswer({1}));
      choice = choice.tap(2);
      expect(choice.picks, [2]);
      choice = choice.toggleBoth();
      expect(choice.complete, isFalse);
      choice = choice.tap(0);
      expect(choice.answer, GuessAnswer({0, 2}));
      // A third lets go of the oldest.
      choice = choice.tap(3);
      expect(choice.answer, GuessAnswer({0, 3}));
      choice = choice.toggleBoth();
      expect(choice.picks, [3]);
      choice = choice.toggleNone();
      expect(choice.complete, isTrue);
      expect(choice.answer.isNone, isTrue);
      expect(choice.tap(1).none, isFalse);
    });

    test('the same two pictures are the same answer in any order', () {
      expect(GuessAnswer([0, 2]), GuessAnswer([2, 0]));
      expect(GuessAnswer([0, 2]).hashCode, GuessAnswer([2, 0]).hashCode);
      expect(GuessAnswer([0]), isNot(GuessAnswer([0, 2])));
    });
  });

  group('tonight', () {
    test('only what both like is shared', () {
      final hand = eveningIdeas.take(4).toList();
      final ids = [for (final idea in hand) idea.id];
      expect(
        sharedYeses(hand, {ids[0], ids[2], ids[3]}, {ids[3], ids[2], ids[1]}),
        [hand[2], hand[3]],
      );
      expect(sharedYeses(hand, {ids[0]}, {ids[1]}), isEmpty);
    });

    test('nobody on a sofa is asked to get up', () {
      final dealer = IdeaDealer(eveningIdeas, Random(1));
      final hand = dealer.deal(
        const TonightFilter(where: IdeaWhere.home, pace: TonightPace.tired),
      );
      expect(hand, hasLength(IdeaDealer.handful));
      expect(hand.every((i) => i.energy == IdeaEnergy.sofa), isTrue);
    });

    test('nothing that costs is offered where nothing may', () {
      const filter = TonightFilter(treat: false);
      expect(
        eveningIdeas.where(filter.allows).every((i) => i.cost == IdeaCost.free),
        isTrue,
      );
    });

    test('every mix of answers has a few ideas, and eight more are others', () {
      for (final where in [null, ...IdeaWhere.values]) {
        for (final pace in [null, ...TonightPace.values]) {
          for (final treat in [true, false]) {
            final dealer = IdeaDealer(eveningIdeas, Random(1));
            final filter = TonightFilter(
              where: where,
              pace: pace,
              treat: treat,
            );
            final hand = dealer.deal(filter);
            expect(
              hand.length,
              greaterThanOrEqualTo(6),
              reason: '$where $pace',
            );
            final again = dealer.deal(filter);
            expect(again, isNotEmpty);
            if (eveningIdeas.where(filter.allows).length > 16) {
              expect(again.toSet().intersection(hand.toSet()), isEmpty);
            }
          }
        }
      }
    });
  });

  group('days', () {
    final today = DateTime(2026, 12, 26);
    SharedPlan plan(DateTime? day, {bool yearly = false}) => SharedPlan(
      id: 'p',
      name: 'A day',
      symbol: 'cake',
      day: day,
      yearly: yearly,
    );

    test('are counted in days and said in words', () {
      expect(daysUntilText(today, today), 'Today');
      expect(daysUntilText(DateTime(2026, 12, 27), today), 'Tomorrow');
      expect(daysUntilText(DateTime(2027, 1, 7), today), 'in 12 days');
      expect(
        planLine(plan(DateTime(2027, 1, 7)), today),
        'Thu 7 January, in 12 days',
      );
      expect(planLine(plan(null), today), 'No day yet');
      expect(planLine(plan(DateTime(2025, 1, 7)), today), 'Tue 7 January 2025');
    });

    test('come back every year only when they were told to', () {
      final once = plan(DateTime(2020, 3, 4));
      expect(once.isPast(today), isTrue);
      final yearly = plan(DateTime(2020, 3, 4), yearly: true);
      expect(yearly.isPast(today), isFalse);
      expect(yearly.nextFrom(today), DateTime(2027, 3, 4));
      expect(plan(DateTime(2020, 12, 26), yearly: true).nextFrom(today), today);
    });

    test('the 29th of February is kept on the 28th', () {
      final leap = plan(DateTime(2024, 2, 29), yearly: true);
      expect(leap.nextFrom(today), DateTime(2027, 2, 28));
      expect(leap.nextFrom(DateTime(2028, 1, 1)), DateTime(2028, 2, 29));
    });

    test('are listed by when they are next', () {
      final records = TogetherRecords(
        plans: [
          plan(DateTime(2027, 5, 1)),
          plan(DateTime(2020, 1, 2), yearly: true),
          plan(null),
          plan(DateTime(2026, 12, 1)),
        ],
      );
      expect(
        [for (final p in records.comingUp(today)) p.nextFrom(today)],
        [DateTime(2027, 1, 2), DateTime(2027, 5, 1)],
      );
      expect(records.ideas, hasLength(1));
      expect(records.been(today), hasLength(1));
    });

    test('together since is a plain length', () {
      expect(lengthSince(today, today), 'Since today');
      expect(lengthSince(DateTime(2026, 12, 25), today), '1 day');
      expect(lengthSince(DateTime(2026, 11, 27), today), '29 days');
      expect(lengthSince(DateTime(2026, 11, 26), today), '1 month');
      expect(
        lengthSince(DateTime(2023, 10, 14), today),
        '3 years and 2 months',
      );
      expect(
        lengthSince(DateTime(2023, 12, 27), today),
        '2 years and 11 months',
      );
      expect(lengthSince(DateTime(2025, 12, 26), today), '1 year');
      expect(
        lengthSince(DateTime(2026, 1, 31), DateTime(2026, 2, 28)),
        '1 month',
      );
    });
  });
}
