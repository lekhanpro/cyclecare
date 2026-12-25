import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../data/json_record_store.dart';

/// One thing someone noticed about their baby's movements, in their words.
///
/// There is no count and no target: the NHS says no set number is normal, and
/// a full bar can delay a call that matters.
class MovementNote {
  const MovementNote({required this.id, required this.at, required this.text});

  final String id;
  final DateTime at;
  final String text;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'text': text,
  };

  static MovementNote? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final at = readDate(json['at']);
    final text = json['text'];
    if (id is! String || at == null || text is! String) return null;
    return MovementNote(id: id, at: at, text: text);
  }
}

final movementNotesProvider =
    AsyncNotifierProvider<MovementNotesNotifier, List<MovementNote>>(
      MovementNotesNotifier.new,
    );

class MovementNotesNotifier extends AsyncNotifier<List<MovementNote>> {
  static const storageKey = 'cc.preg.movement.v1';
  static const _store = JsonRecordStore(storageKey);
  static const _maxNotes = 500;

  // The old kick counter. Read once and left in place, so an older version of
  // the app still finds it.
  static const _oldCountKey = 'cc.preg.kicks';
  static const _oldTimeKey = 'cc.preg.kickSession';

  /// Newest first.
  @override
  Future<List<MovementNote>> build() async {
    final stored = await _store.read();
    if (stored.data.isEmpty) return _fromKickCounter();
    return _sorted(readRows(stored.data['notes'], MovementNote.fromJson));
  }

  Future<List<MovementNote>> _fromKickCounter() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_oldCountKey) ?? 0;
    final at = readDate(prefs.getString(_oldTimeKey));
    if (count <= 0 || at == null) return const [];
    return [
      MovementNote(
        id: 'kicks',
        at: at,
        text:
            '$count ${count == 1 ? 'movement' : 'movements'} tapped in the '
            'earlier kick counter',
      ),
    ];
  }

  Future<void> add(String text) async => _save([
    MovementNote(
      id: newRecordId('mv'),
      at: ref.read(clockProvider)(),
      text: text.trim(),
    ),
    ...await future,
  ]);

  Future<void> remove(String id) async => _save([
    for (final n in await future)
      if (n.id != id) n,
  ]);

  Future<void> _save(List<MovementNote> notes) async {
    final next = _sorted(notes).take(_maxNotes).toList();
    await _store.write({
      'notes': [for (final n in next) n.toJson()],
    });
    state = AsyncData(next);
  }

  static List<MovementNote> _sorted(List<MovementNote> notes) =>
      [...notes]..sort((a, b) => b.at.compareTo(a.at));
}
