import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../data/deck_cards.dart';
import '../data/evening_cards.dart';
import '../data/evening_ideas.dart';
import '../data/together_store.dart';
import '../domain/evening.dart';
import '../domain/evening_idea.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';

const Map<CardDeck, List<DeckCard>> deckCards = {
  CardDeck.easy: easyCards,
  CardDeck.remember: rememberCards,
  CardDeck.whatIf: whatIfCards,
  CardDeck.closer: closerCards,
  CardDeck.thanks: thanksCards,
};

/// The dice, so a test can load them.
final togetherRandomProvider = Provider<Random>((_) => Random());

/// Lives as long as the app is open, so a second evening on the same day starts
/// with other cards. Nothing of it is stored.
final eveningDealerProvider = Provider<EveningDealer>(
  (ref) => EveningDealer(
    cards: eveningCards,
    decks: deckCards,
    random: ref.watch(togetherRandomProvider),
  ),
);

final ideaDealerProvider = Provider<IdeaDealer>(
  (ref) => IdeaDealer(eveningIdeas, ref.watch(togetherRandomProvider)),
);

/// What two people keep on this phone. Never read by the tracker, reports,
/// widgets, search or the assistant, and it never reads them.
final togetherProvider =
    AsyncNotifierProvider<TogetherController, TogetherRecords>(
      TogetherController.new,
    );

class TogetherController extends AsyncNotifier<TogetherRecords> {
  static const _store = TogetherStore();

  Future<void> _writing = Future.value();

  @override
  Future<TogetherRecords> build() => _store.load();

  DateTime get _today => ref.read(todayProvider);

  // ── Kept ──────────────────────────────────────────────────────────────────

  Future<void> keepLine(String line) async {
    final text = _clean(line, lineLimit);
    if (text == null) return;
    await _change(
      (now) => now.copyWith(
        kept: [
          KeptThing(id: newRecordId('line'), text: text, on: _today),
          ...now.kept,
        ],
      ),
    );
  }

  /// Keeps a card, or lets it go when it was kept already.
  Future<void> toggleCard(String cardId, String text) => _change(
    (now) => now.copyWith(
      kept: now.keeps(cardId)
          ? [
              for (final thing in now.kept)
                if (thing.cardId != cardId) thing,
            ]
          : [
              KeptThing(
                id: newRecordId('card'),
                text: text,
                on: _today,
                cardId: cardId,
              ),
              ...now.kept,
            ],
    ),
  );

  Future<void> removeKept(String id) => _change(
    (now) => now.copyWith(
      kept: [
        for (final thing in now.kept)
          if (thing.id != id) thing,
      ],
    ),
  );

  Future<void> removeAllKept() =>
      _change((now) => now.copyWith(kept: const []));

  // ── Plans and days ────────────────────────────────────────────────────────

  Future<void> savePlan({
    String? id,
    required String name,
    required String symbol,
    DateTime? day,
    bool yearly = false,
  }) async {
    final text = _clean(name, planNameLimit);
    if (text == null) return;
    final plan = SharedPlan(
      id: id ?? newRecordId('plan'),
      name: text,
      symbol: symbol,
      day: day == null ? null : calendarDay(day),
      yearly: day != null && yearly,
    );
    await _change(
      (now) => now.copyWith(
        plans: [
          for (final other in now.plans)
            if (other.id == plan.id) plan else other,
          if (now.plans.every((other) => other.id != plan.id)) plan,
        ],
      ),
    );
  }

  Future<void> removePlan(String id) => _change(
    (now) => now.copyWith(
      plans: [
        for (final plan in now.plans)
          if (plan.id != id) plan,
      ],
    ),
  );

  Future<void> setSince(DateTime? day) => _change(
    (now) => now.copyWith(since: () => day == null ? null : calendarDay(day)),
  );

  // ── Decks ─────────────────────────────────────────────────────────────────

  Future<DeckCard?> addCard(CardDeck deck, String words) async {
    final text = _clean(words, lineLimit);
    if (text == null) return null;
    final card = DeckCard(newRecordId('own'), text, own: true);
    await _change(
      (now) => now.copyWith(
        ownCards: {
          ...now.ownCards,
          deck: [...?now.ownCards[deck], card],
        },
      ),
    );
    return card;
  }

  Future<void> removeCard(CardDeck deck, String id) => _change(
    (now) => now.copyWith(
      ownCards: {
        ...now.ownCards,
        deck: [
          for (final card in now.ownCards[deck] ?? const <DeckCard>[])
            if (card.id != id) card,
        ],
      },
    ),
  );

  /// Where [deck] is, so it carries on there.
  Future<void> setSeen(CardDeck deck, List<String> ids) =>
      _change((now) => now.copyWith(seen: {...now.seen, deck: ids}));

  // ── All of it ─────────────────────────────────────────────────────────────

  /// Puts back what was there before, for undo.
  Future<void> restore(TogetherRecords before) => _change((_) => before);

  /// Lines, cards, plans and days, all gone.
  Future<void> removeEverything() => _change((_) => const TogetherRecords());

  /// Shows the change at once and saves in order. When it cannot be saved the
  /// screen goes back to what is stored and the error is passed on.
  Future<void> _change(TogetherRecords Function(TogetherRecords) change) async {
    await future;
    // Read now and not from the future: another change may have come first.
    final next = change(state.requireValue);
    state = AsyncData(next);
    final write = _writing.then((_) => _store.save(next));
    _writing = write.then((_) {}, onError: (_) {});
    try {
      await write;
    } catch (_) {
      state = AsyncData(await _store.load());
      rethrow;
    }
  }

  static String? _clean(String words, int limit) {
    final text = words.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) return null;
    return text.length > limit ? text.substring(0, limit) : text;
  }
}
