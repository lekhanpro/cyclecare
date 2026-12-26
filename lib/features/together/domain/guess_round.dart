/// One picture to pick in Guess me.
class GuessPick {
  const GuessPick(this.symbol, this.label);

  /// An `AppSymbol` name.
  final String symbol;
  final String label;
}

class GuessQuestion {
  const GuessQuestion(this.id, this.text, this.picks);

  final String id;
  final String text;

  /// Always four; a test counts them.
  final List<GuessPick> picks;
}

/// What somebody chose: one picture, two of them, or none.
///
/// Compares by what it holds, so two answers are the same whichever picture
/// was tapped first.
class GuessAnswer {
  GuessAnswer(Iterable<int> picks) : picks = Set.unmodifiable(picks);

  static final GuessAnswer none = GuessAnswer(const {});

  final Set<int> picks;

  bool get isNone => picks.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is GuessAnswer &&
      other.picks.length == picks.length &&
      other.picks.containsAll(picks);

  @override
  int get hashCode => Object.hashAllUnordered(picks);
}

/// Choosing one picture, or two once "Both" is on.
class GuessChoice {
  const GuessChoice({
    this.picks = const [],
    this.both = false,
    this.none = false,
  });

  /// In the order they were tapped.
  final List<int> picks;
  final bool both;
  final bool none;

  bool get complete => none || picks.length == (both ? 2 : 1);

  GuessAnswer get answer => none ? GuessAnswer.none : GuessAnswer(picks);

  GuessChoice tap(int i) {
    if (picks.contains(i)) {
      return GuessChoice(picks: [...picks]..remove(i), both: both);
    }
    // One more than allowed lets go of the oldest.
    final keep = both && picks.isNotEmpty ? [picks.last] : const <int>[];
    return GuessChoice(picks: [...keep, i], both: both);
  }

  GuessChoice toggleBoth() => both
      ? GuessChoice(picks: picks.isEmpty ? const [] : [picks.last])
      : GuessChoice(picks: picks, both: true);

  GuessChoice toggleNone() =>
      none ? const GuessChoice() : const GuessChoice(none: true);
}
