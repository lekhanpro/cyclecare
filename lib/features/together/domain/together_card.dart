/// The five decks of Cards for two.
enum CardDeck {
  easy('easy', 'Easy start', 'Nothing here needs a good answer.'),
  remember('remember', 'Remember when', 'A week together is enough to play.'),
  whatIf('what-if', 'What if', 'No wrong answers. Some very odd ones.'),
  closer('closer', 'Closer', 'These go deeper. Skip as many as you like.'),
  thanks('thanks', 'Thank you', 'For the things that go without saying.');

  const CardDeck(this.id, this.title, this.line);

  /// Used in stored ids and addresses. Never changes.
  final String id;
  final String title;
  final String line;

  static CardDeck? byId(String? id) {
    for (final deck in values) {
      if (deck.id == id) return deck;
    }
    return null;
  }
}

/// One card of a deck. [id] never changes, so a card can be kept and a deck
/// can carry on where it was, whatever happens to the words.
class DeckCard {
  const DeckCard(this.id, this.text, {this.own = false});

  final String id;
  final String text;

  /// Written by the people playing.
  final bool own;
}

/// What a card of an evening asks for.
enum EveningKind {
  talk('Talk'),
  act('Do'),
  guess('Guess'),
  hands('Hands');

  const EveningKind(this.label);
  final String label;
}

/// The mood somebody picks. It is never suggested, and nothing says why.
enum EveningFeel {
  easy('Easy', 'Nothing to live up to'),
  talk('Talk', 'A real conversation'),
  laugh('Laugh', 'Daft on purpose'),
  quiet('Quiet', 'Soft and slow'),
  fresh('Something new', 'Not the usual evening'),
  cosy('Something cosy', 'The usual, on purpose');

  const EveningFeel(this.label, this.line);
  final String label;
  final String line;
}

class EveningCard {
  const EveningCard(
    this.id,
    this.kind,
    this.text,
    this.feels, {
    this.opensCircles = false,
  });

  final String id;
  final EveningKind kind;
  final String text;
  final Set<EveningFeel> feels;

  /// Has a button to the two circles.
  final bool opensCircles;
}
