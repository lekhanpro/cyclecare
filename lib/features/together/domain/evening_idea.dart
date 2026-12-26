import 'dart:math';

enum IdeaWhere { home, out }

enum IdeaCost { free, treat }

enum IdeaEnergy {
  /// Works lying on a sofa.
  sofa,
  easy,
  lively,
}

/// One idea for an evening: what to do and never where or when.
class EveningIdea {
  const EveningIdea(
    this.id,
    this.title,
    this.line, {
    required this.symbol,
    required this.where,
    required this.cost,
    required this.energy,
  });

  final String id;
  final String title;
  final String line;

  /// An `AppSymbol` name.
  final String symbol;
  final IdeaWhere where;
  final IdeaCost cost;
  final IdeaEnergy energy;
}

enum TonightPace { tired, up }

/// What is true tonight. Null is "either".
class TonightFilter {
  const TonightFilter({this.where, this.treat = true, this.pace});

  final IdeaWhere? where;

  /// A small treat is fine. Free ideas are always offered.
  final bool treat;
  final TonightPace? pace;

  bool allows(EveningIdea idea) =>
      (where == null || idea.where == where) &&
      (treat || idea.cost == IdeaCost.free) &&
      switch (pace) {
        null => true,
        // On the sofa at home, or a gentle thing outside.
        TonightPace.tired =>
          idea.energy == IdeaEnergy.sofa ||
              (idea.where == IdeaWhere.out && idea.energy == IdeaEnergy.easy),
        TonightPace.up => idea.energy != IdeaEnergy.sofa,
      };

  TonightFilter copyWith({
    IdeaWhere? Function()? where,
    bool? treat,
    TonightPace? Function()? pace,
  }) => TonightFilter(
    where: where == null ? this.where : where(),
    treat: treat ?? this.treat,
    pace: pace == null ? this.pace : pace(),
  );
}

/// Deals ideas a handful at a time, without repeats until all that fit have
/// been seen.
class IdeaDealer {
  IdeaDealer(this.all, this.random);

  static const int handful = 8;

  final List<EveningIdea> all;
  final Random random;
  final Set<String> _seen = {};

  List<EveningIdea> deal(TonightFilter filter) {
    final fitting = all.where(filter.allows).toList();
    var fresh = [
      for (final idea in fitting)
        if (!_seen.contains(idea.id)) idea,
    ];
    if (fresh.isEmpty) {
      _seen.removeAll([for (final idea in fitting) idea.id]);
      fresh = fitting;
    }
    fresh.shuffle(random);
    final hand = fresh.take(handful).toList();
    _seen.addAll([for (final idea in hand) idea.id]);
    return hand;
  }
}

/// The ideas both said yes to, in the order they were dealt.
///
/// This is all that ever leaves the two private rounds: nothing says who
/// passed on the rest, or that anybody did.
List<EveningIdea> sharedYeses(
  List<EveningIdea> hand,
  Set<String> one,
  Set<String> other,
) => [
  for (final idea in hand)
    if (one.contains(idea.id) && other.contains(idea.id)) idea,
];
