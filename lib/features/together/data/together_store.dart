import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';

/// Everything of Together, under one key: the lines and cards they kept, their
/// plans and days, their own cards, and how far each deck is.
///
/// Every record is a row with an id in one list, so a backup can be merged row
/// by row. It holds nothing about the tracker, and nothing about when or how
/// often anything here was opened.
class TogetherStore {
  const TogetherStore();

  static const storageKey = 'cc.us.v1';
  static const _store = JsonRecordStore(storageKey);
  static const _sinceId = 'since';

  Future<TogetherRecords> load() async => decode((await _store.read()).data);

  /// Throws [StateError] when nothing was saved.
  Future<void> save(TogetherRecords records) => _store.write(encode(records));

  static Map<String, Object?> encode(TogetherRecords records) => {
    'rows': [
      for (final thing in records.kept)
        {
          'id': thing.id,
          'kind': 'kept',
          'text': thing.text,
          'on': _day(thing.on),
          if (thing.cardId != null) 'card': thing.cardId,
        },
      for (final plan in records.plans)
        {
          'id': plan.id,
          'kind': 'plan',
          'name': plan.name,
          'symbol': plan.symbol,
          if (plan.day != null) 'day': _day(plan.day!),
          if (plan.yearly) 'yearly': true,
        },
      for (final MapEntry(key: deck, value: cards) in records.ownCards.entries)
        for (final card in cards)
          {'id': card.id, 'kind': 'own', 'deck': deck.id, 'text': card.text},
      if (records.since != null)
        {'id': _sinceId, 'kind': 'since', 'day': _day(records.since!)},
    ],
    'seen': {
      for (final MapEntry(key: deck, value: ids) in records.seen.entries)
        if (ids.isNotEmpty) deck.id: ids,
    },
  };

  static TogetherRecords decode(Map<String, Object?> data) {
    final kept = <KeptThing>[];
    final plans = <SharedPlan>[];
    final own = <CardDeck, List<DeckCard>>{};
    DateTime? since;
    readRows<void>(data['rows'], (row) {
      final id = row['id'];
      if (id is! String || id.isEmpty) return;
      final day = readDate(row['day']);
      switch (row['kind']) {
        case 'kept':
          final text = _text(row['text'], lineLimit * 2);
          final on = readDate(row['on']);
          if (text == null || on == null) return;
          kept.add(
            KeptThing(
              id: id,
              text: text,
              on: calendarDay(on),
              cardId: _text(row['card'], 80),
            ),
          );
        case 'plan':
          final name = _text(row['name'], planNameLimit);
          if (name == null) return;
          plans.add(
            SharedPlan(
              id: id,
              name: name,
              symbol: _text(row['symbol'], 40) ?? '',
              day: day == null ? null : calendarDay(day),
              yearly: day != null && row['yearly'] == true,
            ),
          );
        case 'own':
          final deck = CardDeck.byId(_text(row['deck'], 40));
          final text = _text(row['text'], lineLimit);
          if (deck == null || text == null) return;
          (own[deck] ??= []).add(DeckCard(id, text, own: true));
        case 'since':
          since = day == null ? null : calendarDay(day);
      }
    });
    kept.sort((a, b) => b.on.compareTo(a.on));
    final seen = data['seen'];
    return TogetherRecords(
      kept: kept,
      plans: plans,
      ownCards: own,
      since: since,
      seen: {
        if (seen is Map)
          for (final deck in CardDeck.values)
            if (seen[deck.id] case final List<Object?> ids)
              deck: [...ids.whereType<String>()],
      },
    );
  }

  static String? _text(Object? value, int limit) {
    if (value is! String) return null;
    final text = value.trim();
    if (text.isEmpty) return null;
    return text.length > limit ? text.substring(0, limit) : text;
  }

  static String _day(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}
