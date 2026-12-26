import 'dart:async';
import 'dart:convert';

import '../domain/shared_space.dart';
import 'partner_storage.dart';

/// The shared spaces on this phone, one per link.
///
/// Changes are applied at once and written one after another, in a queue of its
/// own: a tap never waits for a sync that is running.
class PartnerSpaceStore {
  PartnerSpaceStore(this._storage);

  final PartnerStorage _storage;
  Map<String, SpaceState> _states = const {};
  Future<void> _tail = Future.value();
  bool _closed = false;

  Map<String, SpaceState> get states => _states;

  Future<void> load() async {
    final raw = await _storage.read(PartnerKeys.space);
    if (raw == null) return;
    final read = <String, SpaceState>{};
    try {
      (jsonDecode(raw) as Map).forEach((id, value) {
        try {
          read[id as String] = SpaceState.fromJson(
            (value as Map).cast<String, dynamic>(),
          );
        } catch (_) {
          // One unreadable space must not cost the others.
        }
      });
    } on FormatException {
      return;
    }
    _states = read;
  }

  /// Replaces the space of [id], or removes it when [change] gives null, and
  /// completes once that is saved. If it cannot be saved, nothing has changed.
  Future<void> update(String id, SpaceState? Function(SpaceState now) change) {
    final before = _states[id];
    final now = before ?? const SpaceState();
    final after = change(now);
    if (identical(now, after)) return _tail;
    _set(id, after);
    return _save(() {
      if (identical(_states[id], after)) _set(id, before);
    });
  }

  /// Removes every space whose link is not in [links]. Call it only when the
  /// links could be read: a list that failed to load would clear everything.
  Future<void> keepOnly(Set<String> links) {
    if (_states.keys.every(links.contains)) return _tail;
    final before = _states;
    final after = {
      for (final e in _states.entries)
        if (links.contains(e.key)) e.key: e.value,
    };
    _states = after;
    return _save(() {
      if (identical(_states, after)) _states = before;
    });
  }

  void _set(String id, SpaceState? state) => _states = {
    for (final e in _states.entries)
      if (e.key != id) e.key: e.value,
    if (state != null) id: state,
  };

  Future<void> _save(void Function() undo) {
    final written = _tail.then((_) async {
      if (_closed) return;
      try {
        _states.isEmpty
            ? await _storage.delete(PartnerKeys.space)
            : await _storage.write(
                PartnerKeys.space,
                jsonEncode({
                  for (final e in _states.entries) e.key: e.value.toJson(),
                }),
              );
      } catch (_) {
        undo();
        rethrow;
      }
    });
    _tail = written.then<void>((_) {}, onError: (Object _) {});
    return written;
  }

  /// After this nothing is written any more, so an erase cannot be undone by a
  /// change that was on its way.
  void close() => _closed = true;
}
