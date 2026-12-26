import 'dart:math';

import 'together_card.dart';

/// How long an evening is, in the only way it is ever counted: by its cards.
/// No clock runs.
enum EveningLength {
  ten(10, 3),
  twenty(20, 4),
  forty(40, 6);

  const EveningLength(this.minutes, this.cards);
  final int minutes;
  final int cards;
}

/// Deals the few cards of one Time for two.
///
/// Always a mix, never two of a kind in a row, and never a card twice in one
/// sitting. [dealt] is what this phone has dealt since the app was opened, so a
/// second evening starts somewhere else. It is never stored.
class EveningDealer {
  EveningDealer({
    required this.cards,
    required this.decks,
    required this.random,
    Set<String>? dealt,
  }) : dealt = dealt ?? {};

  final List<EveningCard> cards;
  final Map<CardDeck, List<DeckCard>> decks;
  final Random random;
  final Set<String> dealt;

  static const Map<EveningFeel, List<CardDeck>> _talking = {
    EveningFeel.easy: [CardDeck.easy, CardDeck.remember],
    EveningFeel.talk: [CardDeck.closer, CardDeck.remember, CardDeck.thanks],
    EveningFeel.laugh: [CardDeck.whatIf, CardDeck.easy],
    EveningFeel.quiet: [CardDeck.thanks],
    EveningFeel.fresh: [CardDeck.whatIf],
    EveningFeel.cosy: [CardDeck.remember, CardDeck.thanks],
  };

  /// The kinds of card, in order. The first is always easy to start on.
  static List<EveningKind> shape(EveningLength length, EveningFeel feel) {
    const talk = EveningKind.talk,
        act = EveningKind.act,
        guess = EveningKind.guess,
        hands = EveningKind.hands;
    final gentle =
        feel == EveningFeel.quiet ||
        feel == EveningFeel.cosy ||
        feel == EveningFeel.talk;
    return switch (length) {
      EveningLength.ten => gentle ? [talk, act, hands] : [guess, talk, act],
      EveningLength.twenty =>
        gentle ? [guess, talk, act, hands] : [guess, act, talk, hands],
      EveningLength.forty =>
        gentle
            ? [guess, talk, act, talk, hands, talk]
            : [guess, talk, act, guess, hands, act],
    };
  }

  List<EveningCard> deal(EveningLength length, EveningFeel feel) {
    final hand = <EveningCard>[];
    for (final kind in shape(length, feel)) {
      hand.add(_pick(kind, feel, hand)!);
    }
    return hand;
  }

  /// Another card for the place of [hand]`[at]`, of another kind where that
  /// does not put two of a kind side by side. Null when there is none left.
  EveningCard? instead(List<EveningCard> hand, int at, EveningFeel feel) {
    final now = hand[at].kind;
    final beside = {
      if (at > 0) hand[at - 1].kind,
      if (at < hand.length - 1) hand[at + 1].kind,
    };
    final order = [
      for (final kind in EveningKind.values)
        if (kind != now && kind != EveningKind.hands && !beside.contains(kind))
          kind,
      now,
      EveningKind.talk,
    ];
    for (final kind in order) {
      final card = _pick(kind, feel, hand, repeats: false);
      if (card != null) return card;
    }
    return null;
  }

  EveningCard? _pick(
    EveningKind kind,
    EveningFeel feel,
    List<EveningCard> hand, {
    bool repeats = true,
  }) {
    final held = {for (final card in hand) card.id};
    final pool = [
      for (final card in cards)
        if (card.kind == kind && card.feels.contains(feel)) card,
      if (kind == EveningKind.talk)
        for (final deck in _talking[feel]!)
          for (final card in decks[deck]!)
            EveningCard(card.id, EveningKind.talk, card.text, {feel}),
    ].where((card) => !held.contains(card.id)).toList();
    var fresh = pool.where((card) => !dealt.contains(card.id)).toList();
    if (fresh.isEmpty && repeats) fresh = pool;
    if (fresh.isEmpty) return null;
    final card = fresh[random.nextInt(fresh.length)];
    dealt.add(card.id);
    return card;
  }
}

/// How an evening ends. One is drawn each time.
const List<({String title, String line})> eveningClosings = [
  (
    title: 'That was your time.',
    line: 'Put the phone down now. You two carry on.',
  ),
  (
    title: 'No more cards.',
    line: 'The rest of the evening is yours, and it needs no phone.',
  ),
  (
    title: 'That is all from here.',
    line: 'Finish the story you were in the middle of.',
  ),
  (
    title: 'Good place to stop.',
    line: 'Stay where you are for a bit. Nothing else is coming.',
  ),
  (
    title: 'The phone is done.',
    line: 'Turn it over, and see what happens next.',
  ),
];
