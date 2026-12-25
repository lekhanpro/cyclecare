import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/json_record_store.dart';
import '../domain/pregnancy_lists.dart';

/// Ticks, added lines and birth preferences for one pregnancy.
class PregnancyLists {
  const PregnancyLists({
    this.done = const {},
    this.added = const [],
    this.preferences = const {},
    this.maternityPhone = '',
  });

  final Set<String> done;
  final List<AddedListItem> added;

  /// Topic id to the person's own words.
  final Map<String, String> preferences;

  /// The person's own maternity unit or clinic number, typed by them.
  final String maternityPhone;

  List<AddedListItem> addedTo(PregnancyListKind kind) =>
      added.where((i) => i.kind == kind).toList();

  Map<String, Object?> toJson() => {
    'done': done.toList(),
    'added': [for (final i in added) i.toJson()],
    'preferences': preferences,
    'maternityPhone': maternityPhone,
  };

  factory PregnancyLists.fromJson(Map<String, Object?> json) {
    final done = json['done'];
    final preferences = json['preferences'];
    return PregnancyLists(
      done: done is List ? done.whereType<String>().toSet() : const {},
      added: readRows(json['added'], AddedListItem.fromJson),
      preferences: preferences is Map
          ? {
              for (final e in preferences.entries)
                if (e.value is String) '${e.key}': e.value as String,
            }
          : const {},
      maternityPhone: json['maternityPhone'] is String
          ? json['maternityPhone'] as String
          : '',
    );
  }

  PregnancyLists copyWith({
    Set<String>? done,
    List<AddedListItem>? added,
    Map<String, String>? preferences,
    String? maternityPhone,
  }) => PregnancyLists(
    done: done ?? this.done,
    added: added ?? this.added,
    preferences: preferences ?? this.preferences,
    maternityPhone: maternityPhone ?? this.maternityPhone,
  );
}

final pregnancyListsProvider =
    AsyncNotifierProvider<PregnancyListsNotifier, PregnancyLists>(
      PregnancyListsNotifier.new,
    );

class PregnancyListsNotifier extends AsyncNotifier<PregnancyLists> {
  static const storageKey = 'cc.preg.lists.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  Future<PregnancyLists> build() async =>
      PregnancyLists.fromJson((await _store.read()).data);

  Future<void> _save(PregnancyLists next) async {
    await _store.write(next.toJson());
    state = AsyncData(next);
  }

  Future<void> toggle(String id) async {
    final current = await future;
    final done = {...current.done};
    if (!done.remove(id)) done.add(id);
    await _save(current.copyWith(done: done));
  }

  Future<void> add(PregnancyListKind kind, String text) async {
    if (text.trim().isEmpty) return;
    final current = await future;
    await _save(
      current.copyWith(
        added: [
          ...current.added,
          AddedListItem(
            id: newRecordId('item'),
            kind: kind,
            text: text.trim(),
          ),
        ],
      ),
    );
  }

  Future<void> remove(String id) async {
    final current = await future;
    await _save(
      current.copyWith(
        added: [
          for (final i in current.added)
            if (i.id != id) i,
        ],
        done: {...current.done}..remove(id),
      ),
    );
  }

  Future<void> setPreference(String topic, String text) async {
    final current = await future;
    final next = {...current.preferences};
    if (text.trim().isEmpty) {
      next.remove(topic);
    } else {
      next[topic] = text.trim();
    }
    await _save(current.copyWith(preferences: next));
  }

  Future<void> setMaternityPhone(String phone) async =>
      _save((await future).copyWith(maternityPhone: phone.trim()));

  /// A new pregnancy starts with nothing ticked. Added lines and the phone
  /// number stay, because people reuse them.
  Future<void> startNewPregnancy() async {
    final current = await future;
    await _save(
      current.copyWith(
        done: {
          for (final id in current.done)
            if (id.startsWith('pre.')) id,
        },
        preferences: const {},
      ),
    );
  }
}
