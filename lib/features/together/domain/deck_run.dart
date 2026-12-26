import 'dart:math';

import 'together_card.dart';

/// One deck on the table: which cards are still to come.
///
/// A card that has been passed does not come back until the deck is finished.
/// Cards somebody adds join the ones still to come.
class DeckRun {
  DeckRun({
    required List<DeckCard> cards,
    required Iterable<String> seen,
    required this.random,
  }) : _all = [...cards],
       _seen = {
         for (final id in seen)
           if (cards.any((card) => card.id == id)) id,
       } {
    _left = [
      for (final card in _all)
        if (!_seen.contains(card.id)) card,
    ]..shuffle(random);
  }

  final Random random;
  final List<DeckCard> _all;
  final Set<String> _seen;
  late List<DeckCard> _left;

  DeckCard? get current => _left.firstOrNull;

  /// The card under the one on top.
  DeckCard? get after => _left.length > 1 ? _left[1] : null;
  bool get finished => _left.isEmpty;

  /// To store, so the deck carries on where it was.
  List<String> get seen => List.unmodifiable(_seen);

  /// Past the card on top.
  void next() {
    if (_left.isEmpty) return;
    _seen.add(_left.removeAt(0).id);
  }

  /// Mixes what is still to come. Another card comes to the top where there is
  /// one.
  void shuffle() {
    if (_left.length < 2) return;
    final top = _left.first;
    _left.shuffle(random);
    if (identical(_left.first, top)) _left.add(_left.removeAt(0));
  }

  /// The whole deck again.
  void restart() {
    _seen.clear();
    _left = [..._all]..shuffle(random);
  }

  /// Goes to the top, so whoever wrote it sees it.
  void add(DeckCard card) {
    _all.add(card);
    _left.insert(0, card);
  }

  void remove(String id) {
    _all.removeWhere((card) => card.id == id);
    _left.removeWhere((card) => card.id == id);
    _seen.remove(id);
  }
}
