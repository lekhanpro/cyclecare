import '../../together/data/deck_cards.dart';
import '../../together/domain/together_card.dart';

/// What the date chooses: the question in the window and the thing to read.
/// Nothing else may choose them, or a change on this page would mean something.
class RoomEdition {
  const RoomEdition._(this._day);
  factory RoomEdition.of(DateTime day) => RoomEdition._(
    DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(2026)).inDays,
  );

  final int _day;

  /// Short enough for a window. In the order of their decks.
  static final List<DeckCard> questions = [
    for (final card in [...easyCards, ...whatIfCards])
      if (card.text.length <= 54) card,
  ];

  /// The question of the day, or the [next]th after it for whoever wants another.
  String question([int next = 0]) =>
      questions[(_day + next) % questions.length].text;

  /// Two articles and a subject that suit any two people on any day: none about
  /// loss, a pregnancy, a birth, trying, or menopause.
  RoomRead get read => RoomRead.values[_day % RoomRead.values.length];

  /// Over the question, by the hour on this phone.
  static String askAt(DateTime now) => switch (now.hour) {
    >= 5 && < 11 => 'To ask at breakfast',
    >= 11 && < 16 => 'To ask over lunch',
    >= 16 && < 21 => 'To ask over dinner',
    _ => 'To ask before bed',
  };
}

enum RoomRead {
  cycle('How a cycle works', article: 'cycle-phases'),
  products('What to buy', article: 'period-products'),
  yourself('Looking after yourself', topic: 'yourself');

  const RoomRead(this.title, {this.article, this.topic});
  final String title;
  final String? article;
  final String? topic;
}
