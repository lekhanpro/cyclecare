import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_offers.dart';
import 'package:cyclecare/features/partner/domain/partner_topics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every sentence a partner reads in the offers and the subjects.
Map<String, String> _copy() => {
  for (final o in partnerOffers)
    for (final (i, line) in [o.title, o.line, o.ask, ...o.steps].indexed)
      'offer ${o.id} $i': line,
  for (final t in partnerTopics) ...{
    'topic ${t.id}': t.title,
    for (final (i, c) in t.cards.indexed)
      'topic ${t.id} $i': '${c.idea} ${c.text} ${c.action}',
    for (final (i, line) in (t.help?.lines ?? const <String>[]).indexed)
      'topic ${t.id} help $i': line,
  },
};

void main() {
  test('every pick under "What helps me" has a how-to', () {
    for (final idea in HelpIdea.values) {
      expect(partnerOfferFor(idea).idea, idea);
    }
    final ids = {for (final o in partnerOffers) o.id};
    expect(ids, hasLength(partnerOffers.length));
  });

  test('every offer starts with a question and is short to do', () {
    for (final o in partnerOffers) {
      expect(o.ask, contains('?'), reason: o.id);
      expect(o.steps.length, inInclusiveRange(3, 4), reason: o.id);
    }
    // What is offered for pain names where that comes from.
    for (final o in partnerOffers.where((o) => o.forPain)) {
      expect(o.sources, isNotEmpty, reason: o.id);
    }
    expect(partnerOfferById('rub').steps.join(), contains('stop'));
  });

  test('the offer of the day is theirs where they chose, and only the date '
      'moves it', () {
    final day = DateTime(2026, 12, 26);
    const picks = [HelpIdea.heat, HelpIdea.rest, HelpIdea.listen];
    final seen = <HelpIdea?>{};
    for (var i = 0; i < 3; i++) {
      final now = partnerOfferOfTheDay(picks, DateTime(2026, 12, 26 + i));
      expect(now.chosen, isTrue);
      seen.add(now.offer.idea);
    }
    expect(seen, picks.toSet(), reason: 'each has its turn');
    // The hour and a clock change do not change it.
    expect(
      partnerOfferOfTheDay(picks, DateTime(2026, 12, 26, 23)).offer,
      same(partnerOfferOfTheDay(picks, day).offer),
    );
    final general = partnerOfferOfTheDay(const [], day);
    expect(general.chosen, isFalse);
    expect(general.offer.forPain, isFalse, reason: 'it guesses no pain');
    expect(
      partnerGeneralOffers(without: {general.offer.id}),
      isNot(contains(general.offer)),
    );
  });

  test('ten subjects, always the same, each one idea and one thing to do', () {
    expect(
      [for (final t in partnerTopics) t.id],
      [
        'cramps',
        'pms',
        'first_days',
        'heavy',
        'conceive',
        'pregnancy',
        'after_birth',
        'loss',
        'menopause',
        'yourself',
      ],
    );
    for (final t in partnerTopics) {
      expect(appSymbols, contains(t.symbol), reason: t.id);
      expect(t.cards.length, inInclusiveRange(4, 5), reason: t.id);
      expect(t.sources, isNotEmpty, reason: t.id);
      expect(partnerTopicMinutes(t), inInclusiveRange(2, 5), reason: t.id);
      for (final c in t.cards) {
        expect(appSymbols, contains(c.symbol), reason: '${t.id}: ${c.idea}');
        expect(c.action, isNotEmpty);
        expect(c.text.length, lessThan(230), reason: '${t.id}: ${c.idea}');
      }
      for (final id in t.articles) {
        expect(articleById(id), isNotNull, reason: '${t.id}: $id');
      }
    }
  });

  test('crisis, emergency and loss lines say what their sources say', () {
    TopicHelp help(String id) =>
        partnerTopics.firstWhere((t) => t.id == id).help!;
    Set<String> publishers(String id) => {
      for (final s in partnerTopics.firstWhere((t) => t.id == id).sources)
        s.publisher,
    };

    final pmdd = help('pms');
    expect(pmdd.numbers, TopicNumbers.crisis);
    expect(pmdd.lines.join(' '), contains('Are you thinking about suicide?'));
    expect(pmdd.lines.join(' '), contains('Do not leave them on their own'));
    expect(pmdd.lines.join(' '), contains('call emergency services now'));
    expect(publishers('pms'), containsAll(['NHS', 'Rethink Mental Illness']));

    final birth = help('after_birth');
    expect(birth.title, 'Postpartum psychosis is an emergency');
    expect(birth.numbers, TopicNumbers.emergency);
    expect(birth.lines.join(' '), contains('may not realise they are ill'));
    expect(birth.lines.join(' '), contains('the same day'));

    final loss = help('loss');
    expect(loss.numbers, TopicNumbers.crisis);
    expect(loss.links.map((l) => l.$3), [
      'https://findahelpline.com/',
      'https://www.miscarriageuk.org/get-support/',
      'https://www.nhs.uk/conditions/miscarriage/afterwards/',
    ]);

    // Pain and bleeding use the words the person themself gets.
    expect(help('cramps').lines, urgentAdvice(UrgentReason.severePain).body);
    expect(help('heavy').lines, urgentAdvice(UrgentReason.heavyBleeding).body);
  });

  test('a phone number stands only in the list by country', () {
    final number = RegExp(r'\b(999|911|112|111|988)\b|\d{4,}');
    for (final MapEntry(:key, :value) in _copy().entries) {
      expect(number.hasMatch(value), isFalse, reason: '$key: $value');
    }
  });

  test('no copy assumes who a partner is, blames a phase or gives orders', () {
    // "women" stands once, where a source counts couples.
    final banned = RegExp(
      r'\b(husband|wife|boyfriend|girlfriend|he|she|his|her|hers|him|ladies|'
      r'moody|hormonal|hormones|luteal|follicular|fertile now|safe days|'
      r'at her|your job|you should|guaranteed|proven)\b|—',
      caseSensitive: false,
    );
    for (final MapEntry(:key, :value) in _copy().entries) {
      expect(banned.firstMatch(value)?[0], isNull, reason: '$key: $value');
    }
    // Nothing funny, and no next time, about a loss.
    final loss = partnerTopics.firstWhere((t) => t.id == 'loss');
    for (final card in loss.cards.skip(1)) {
      expect(card.text, isNot(contains('next time')));
      expect(card.action, isNot(contains('next time')));
    }
  });

  test('each small thing has a picture of its own', () {
    expect(AboutLine.values, hasLength(10));
    final symbols = [for (final line in AboutLine.values) line.symbol];
    expect(symbols.toSet(), hasLength(10));
    for (final s in symbols) {
      expect(appSymbols, contains(s));
    }
  });
}
