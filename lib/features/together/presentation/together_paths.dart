import '../domain/together_card.dart';

/// The addresses of Together.
abstract final class TogetherPaths {
  static const home = '/together';
  static const time = '/together/time';
  static const cards = '/together/cards';
  static const guess = '/together/guess';
  static const tonight = '/together/tonight';
  static const plans = '/together/plans';
  static const hands = '/together/hands';
  static const warmth = '/together/warmth';
  static const listen = '/together/listen';
  static const kept = '/together/kept';

  static String deck(CardDeck deck) => '$cards/${deck.id}';

  /// Whether [path] belongs to Together.
  static bool owns(String path) => path == home || path.startsWith('$home/');
}
