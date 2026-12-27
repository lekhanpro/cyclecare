import 'dart:io';

import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/data/evening_cards.dart';
import 'package:cyclecare/features/together/data/evening_ideas.dart';
import 'package:cyclecare/features/together/data/guess_questions.dart';
import 'package:cyclecare/features/together/domain/evening.dart';
import 'package:cyclecare/features/together/domain/evening_idea.dart';
import 'package:cyclecare/features/together/domain/together_card.dart';
import 'package:cyclecare/features/together/presentation/plans_screen.dart';
import 'package:cyclecare/features/together/presentation/together_kit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Never on a card, whoever plays: docs/architecture/together-brief.md, rule 3,
/// and partner-safety.md, "Words". Whole words, so "thin" does not catch
/// "thing".
final _banned = RegExp(
  r'\b('
  // Sex and bodies.
  r'sex\w*|intima\w*|naked|undress\w*|strip|kiss\w*|flirt\w*|seduc\w*|naughty|'
  r'dares?|lust\w*|orgasm\w*|bod(y|ies)|weigh\w*|diets?|dieting|fat|skinny|'
  r'slim|calor\w*|pretty|handsome|beautiful|ugly|'
  // Babies, children, family plans, fertility, periods and moods from them.
  r'bab(y|ies)|child\w*|kids?|pregnan\w*|births?|parents?|famil(y|ies)|'
  r'mothers?|fathers?|mums?|moms?|dads?|fertil\w*|ovulat\w*|concei\w*|'
  r'miscarr\w*|periods?|cycles?|hormon\w*|pms|cramps?|moody|'
  // Money.
  r'money|salar(y|ies)|debts?|rent|mortgage|afford\w*|rich|poor|savings|pay|'
  r'paid|wages?|'
  // Exes, past hurt, tests of love.
  r'ex|exes|cheat\w*|jealous\w*|betray\w*|hurts?|regret\w*|resent\w*|'
  r'forgiv\w*|breakups?|divorce\w*|loves? more|prove|trust score|'
  // Words that guess who they are.
  r'husbands?|wife|wives|boyfriends?|girlfriends?|spouse|marr(y|ied|iage)|'
  r'weddings?|he|she|him|her|his|hers|himself|herself|ladies|guys|'
  // Death, drink, faith.
  r'die|dies|died|dead|death|funeral|wine|beer|drunk|cocktails?|alcohol|'
  r'pray\w*|god|'
  // Pressure, and promises.
  r'streaks?|points?|scores?|winners?|losers?|levels?|every couple|'
  r'real couples|proven|therap\w*|next year|our future|should have said'
  r')\b',
  caseSensitive: false,
);

void main() {
  final decks = [
    for (final cards in deckCards.values)
      for (final card in cards) (card.id, card.text),
  ];
  final evening = [for (final card in eveningCards) (card.id, card.text)];
  final guesses = [
    for (final q in guessQuestions) ...[
      ('guess/${q.id}', q.text),
      for (final pick in q.picks) ('guess/${q.id}', pick.label),
    ],
  ];
  final ideas = [
    for (final idea in eveningIdeas) ...[
      ('idea/${idea.id}', idea.title),
      ('idea/${idea.id}', idea.line),
    ],
  ];
  final rest = [
    for (final deck in CardDeck.values) ('deck/${deck.id}', deck.line),
    for (final feel in EveningFeel.values)
      ('feel/${feel.name}', '${feel.label} ${feel.line}'),
    for (final end in eveningClosings) ('end', '${end.title} ${end.line}'),
  ];

  test('no card carries a banned word or topic', () {
    for (final (id, text) in [
      ...decks,
      ...evening,
      ...guesses,
      ...ideas,
      ...rest,
    ]) {
      expect(_banned.stringMatch(text), isNull, reason: '$id: $text');
    }
  });

  test('the banned list catches what it should', () {
    for (final text in [
      'Would she like it?',
      'Your body tonight',
      'Our kids',
      'Who loves more?',
      'It is her period',
      'Your ex',
    ]) {
      expect(_banned.hasMatch(text), isTrue, reason: text);
    }
    expect(_banned.hasMatch('This thing is here, there and wherever'), isFalse);
  });

  test('words are plain: no emoji, no long dashes, no shouting', () {
    final odd = RegExp(r'[^\x20-\x7Eé]');
    for (final (id, text) in [...decks, ...evening, ...guesses, ...ideas]) {
      expect(odd.stringMatch(text), isNull, reason: '$id: $text');
      expect(text, isNot(contains('!')), reason: id);
      expect(text.trim(), text, reason: id);
      expect(text.length, lessThanOrEqualTo(140), reason: id);
    }
  });

  test('five decks of thirty or more, and nothing is there twice', () {
    expect(deckCards.keys, CardDeck.values);
    for (final MapEntry(key: deck, value: cards) in deckCards.entries) {
      expect(cards.length, greaterThanOrEqualTo(30), reason: deck.title);
      for (final card in cards) {
        expect(card.id, startsWith('${deck.id}/'));
      }
    }
    final all = [...decks, ...evening];
    expect({for (final (id, _) in all) id}, hasLength(all.length));
    String plain(String text) =>
        text.toLowerCase().replaceAll(RegExp('[^a-z ]'), '');
    final texts = <String, String>{};
    for (final (id, text) in all) {
      expect(
        texts[plain(text)],
        isNull,
        reason: '$id is ${texts[plain(text)]}',
      );
      texts[plain(text)] = id;
    }
  });

  test('no two cards open with the same six words', () {
    final openings = <String, String>{};
    for (final (id, text) in [...decks, ...evening]) {
      final words = text.toLowerCase().split(' ');
      if (words.length < 7) continue;
      final opening = words.take(6).join(' ');
      expect(openings[opening], isNull, reason: '$id and ${openings[opening]}');
      openings[opening] = id;
    }
  });

  test('every feel has enough of each kind for the longest evening', () {
    for (final feel in EveningFeel.values) {
      for (final kind in EveningKind.values) {
        final count = eveningCards
            .where((c) => c.kind == kind && c.feels.contains(feel))
            .length;
        if (kind == EveningKind.talk) continue;
        expect(
          count,
          greaterThanOrEqualTo(kind == EveningKind.hands ? 2 : 3),
          reason: '$feel $kind',
        );
      }
    }
    // New and cosy weigh the same.
    int count(EveningFeel feel) =>
        eveningCards.where((c) => c.feels.contains(feel)).length;
    expect(
      (count(EveningFeel.fresh) - count(EveningFeel.cosy)).abs(),
      lessThanOrEqualTo(4),
    );
  });

  test('a question has four pictures, all of them different', () {
    expect(guessQuestions.length, greaterThanOrEqualTo(25));
    expect({
      for (final q in guessQuestions) q.id,
    }, hasLength(guessQuestions.length));
    for (final q in guessQuestions) {
      expect(q.picks, hasLength(4), reason: q.id);
      expect({for (final p in q.picks) p.symbol}, hasLength(4), reason: q.id);
      expect({for (final p in q.picks) p.label}, hasLength(4), reason: q.id);
      for (final p in q.picks) {
        expect(appSymbols, contains(p.symbol), reason: q.id);
      }
    }
  });

  test('sixty ideas, half free and at home, fifteen for a sofa', () {
    expect(eveningIdeas.length, greaterThanOrEqualTo(60));
    expect({
      for (final i in eveningIdeas) i.id,
    }, hasLength(eveningIdeas.length));
    expect(
      eveningIdeas
          .where((i) => i.where == IdeaWhere.home && i.cost == IdeaCost.free)
          .length,
      greaterThanOrEqualTo(eveningIdeas.length / 2),
    );
    expect(
      eveningIdeas.where((i) => i.energy == IdeaEnergy.sofa).length,
      greaterThanOrEqualTo(15),
    );
    // Each has a picture of its own.
    expect({
      for (final i in eveningIdeas) i.symbol,
    }, hasLength(eveningIdeas.length));
    for (final i in eveningIdeas) {
      expect(appSymbols, contains(i.symbol), reason: i.id);
    }
  });

  test('every feel and every picture of a plan can be drawn', () {
    for (final feel in EveningFeel.values) {
      expect(appSymbols, contains(feel.symbol));
    }
    expect({
      for (final (s, _) in planPictures) s,
    }, hasLength(planPictures.length));
    for (final (symbol, _) in planPictures) {
      expect(appSymbols, contains(symbol));
    }
  });

  test(
    'Together reads nothing of the tracker, and the tracker nothing of it',
    () {
      final imports = RegExp(r"^(?:import|export) '([^']+)'", multiLine: true);
      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final path = file.path.replaceAll(r'\', '/');
        final used = [
          for (final m in imports.allMatches(file.readAsStringSync())) m[1]!,
        ];
        if (path.contains('features/together/')) {
          // Only the question whether Together exists here asks the settings.
          if (path.endsWith('together_access.dart')) continue;
          for (final other in used) {
            // Whether what is kept may be shown beside a new connection. It
            // knows ids of connections and nothing from the tracker.
            if (other.endsWith('partner/application/partner_together.dart')) {
              continue;
            }
            // The furniture. It knows the hour and nothing else; room_test holds
            // it to that.
            if (other.contains('partner/room/')) continue;
            expect(
              RegExp(
                '(tracking|health|partner|patterns|journal|modes|stages|ai|pet|'
                'birth_control|period_care)/',
              ).hasMatch(other),
              isFalse,
              reason: '$path uses $other',
            );
          }
        } else if (RegExp(
          'features/(tracking|ai|widgets|stories|patterns|pet|journal|health|'
          'reminders|settings)/',
        ).hasMatch(path)) {
          for (final other in used) {
            expect(
              RegExp(r'together/(data|domain|application)/').hasMatch(other),
              isFalse,
              reason: '$path uses $other',
            );
          }
        }
      }
    },
  );
}
