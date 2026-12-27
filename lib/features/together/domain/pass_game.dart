import 'package:flutter/foundation.dart';

/// Where a phone that is passed between two people is.
enum PassStage {
  /// The first person answers, alone.
  first,

  /// The answer is covered and the phone changes hands.
  cover,

  /// The second person answers, alone.
  second,

  /// Both answers are open.
  open,
}

/// Passing one phone between two people who each answer in private.
///
/// It keeps the first answer to itself until the second is in: [answers] is
/// null at every other moment, so no screen can show, or hint at, what is
/// covered. It holds nothing longer than the round and stores nothing.
///
/// Used by Guess me and Tonight?, and fit for any question for two that both
/// answer on one phone.
class PassGame<A> extends ChangeNotifier {
  PassStage get stage => _stage;
  PassStage _stage = PassStage.first;

  A? _first;
  A? _second;

  /// Both answers, once both are in. Never one alone.
  ({A first, A second})? get answers => _stage == PassStage.open
      ? (first: _first as A, second: _second as A)
      : null;

  /// The answer of whoever holds the phone.
  void answer(A value) {
    switch (_stage) {
      case PassStage.first:
        _first = value;
        _stage = PassStage.cover;
      case PassStage.second:
        _second = value;
        _stage = PassStage.open;
      case PassStage.cover:
      case PassStage.open:
        return;
    }
    notifyListeners();
  }

  /// The other person has the phone.
  void uncover() {
    if (_stage != PassStage.cover) return;
    _stage = PassStage.second;
    notifyListeners();
  }

  /// A new round. What was answered is forgotten.
  void again() {
    _first = null;
    _second = null;
    _stage = PassStage.first;
    notifyListeners();
  }
}
