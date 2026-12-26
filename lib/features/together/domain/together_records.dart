import '../../../core/utils/calendar_day.dart';
import 'together_card.dart';

/// Longest line anybody can keep or write.
const int lineLimit = 140;

/// Longest name of a plan or a day.
const int planNameLimit = 60;

/// A line or a card somebody chose to keep.
class KeptThing {
  const KeptThing({
    required this.id,
    required this.text,
    required this.on,
    this.cardId,
  });

  final String id;

  /// The words as they were when they were kept.
  final String text;
  final DateTime on;

  /// Set when it is a card of a deck.
  final String? cardId;

  bool get isCard => cardId != null;
}

/// Something to do together, or a day that matters. Typed by hand. An idea has
/// no [day] yet.
class SharedPlan {
  const SharedPlan({
    required this.id,
    required this.name,
    required this.symbol,
    this.day,
    this.yearly = false,
  });

  final String id;
  final String name;

  /// An `AppSymbol` name.
  final String symbol;
  final DateTime? day;
  final bool yearly;

  /// The day it is next, or its only day. Null for an idea.
  DateTime? nextFrom(DateTime today) {
    final first = day;
    if (first == null) return null;
    if (!yearly || !first.isBefore(calendarDay(today))) return first;
    for (var year = today.year; ; year++) {
      final next = _inYear(first, year);
      if (!next.isBefore(calendarDay(today))) return next;
    }
  }

  bool isPast(DateTime today) =>
      nextFrom(today)?.isBefore(calendarDay(today)) ?? false;

  /// The 29th of February is kept on the 28th in other years.
  static DateTime _inYear(DateTime day, int year) {
    final same = DateTime(year, day.month, day.day);
    return same.month == day.month ? same : DateTime(year, day.month + 1, 0);
  }
}

/// "Today", "Tomorrow", "in 12 days". Never a countdown to anything they did
/// not type.
String daysUntilText(DateTime day, DateTime today) =>
    switch (calendarDaysBetween(today, day)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      final n when n > 0 => 'in $n days',
      final n => '${-n} days ago',
    };

/// "3 years and 2 months". Whole months, and days in the first one.
String lengthSince(DateTime since, DateTime today) {
  final from = calendarDay(since), to = calendarDay(today);
  if (!from.isBefore(to)) return 'Since today';
  var months = (to.year - from.year) * 12 + to.month - from.month;
  if (to.day < _dayIn(to, from.day)) months--;
  String count(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
  if (months <= 0) return count(calendarDaysBetween(from, to), 'day');
  final years = months ~/ 12, rest = months % 12;
  return [
    if (years > 0) count(years, 'year'),
    if (rest > 0) count(rest, 'month'),
  ].join(' and ');
}

/// [day] of the month of [month], or its last day.
int _dayIn(DateTime month, int day) {
  final last = DateTime(month.year, month.month + 1, 0).day;
  return day > last ? last : day;
}

/// Everything the couple keeps on this phone. All of it was typed or kept on
/// purpose, except how far each deck is.
class TogetherRecords {
  const TogetherRecords({
    this.kept = const [],
    this.plans = const [],
    this.ownCards = const {},
    this.seen = const {},
    this.since,
  });

  /// Newest first.
  final List<KeptThing> kept;
  final List<SharedPlan> plans;
  final Map<CardDeck, List<DeckCard>> ownCards;

  /// Cards already passed, by deck, so none comes twice before its deck ends.
  final Map<CardDeck, List<String>> seen;

  /// "Together since". Null until somebody types it.
  final DateTime? since;

  bool get isEmpty =>
      kept.isEmpty &&
      plans.isEmpty &&
      since == null &&
      ownCards.values.every((cards) => cards.isEmpty);

  bool keeps(String cardId) => kept.any((thing) => thing.cardId == cardId);

  /// Days still to come, soonest first.
  List<SharedPlan> comingUp(DateTime today) {
    final ahead = [
      for (final plan in plans)
        if (plan.day != null && !plan.isPast(today)) plan,
    ];
    ahead.sort((a, b) => a.nextFrom(today)!.compareTo(b.nextFrom(today)!));
    return ahead;
  }

  List<SharedPlan> get ideas => [
    for (final plan in plans)
      if (plan.day == null) plan,
  ];

  /// Days that have been, latest first.
  List<SharedPlan> been(DateTime today) => [
    for (final plan in plans)
      if (plan.isPast(today)) plan,
  ]..sort((a, b) => b.day!.compareTo(a.day!));

  TogetherRecords copyWith({
    List<KeptThing>? kept,
    List<SharedPlan>? plans,
    Map<CardDeck, List<DeckCard>>? ownCards,
    Map<CardDeck, List<String>>? seen,
    DateTime? Function()? since,
  }) => TogetherRecords(
    kept: kept ?? this.kept,
    plans: plans ?? this.plans,
    ownCards: ownCards ?? this.ownCards,
    seen: seen ?? this.seen,
    since: since == null ? this.since : since(),
  );
}
