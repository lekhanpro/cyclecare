import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../domain/condition_packs.dart';
import '../domain/pain_entry.dart';
import '../domain/pain_history.dart';

export '../domain/pain_entry.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Health state, kept on the phone only: which conditions someone says apply to
// them, and their pain diary.
// ─────────────────────────────────────────────────────────────────────────────

/// Conditions the person marked as theirs, by id. The words live in
/// `condition_packs.dart`, so they can be corrected without a migration.
class MyConditionsNotifier extends Notifier<List<String>> {
  static const _key = 'cyclecare.health_conditions.v1';

  late Future<void> _ready;

  @override
  List<String> build() {
    _ready = _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getStringList(_key) ?? const [];
  }

  bool has(String id) => state.contains(id);

  Future<void> toggle(String id) async {
    // A tap before the first read finishes must not replace the stored list.
    await _ready;
    final next = state.contains(id)
        ? state.where((existing) => existing != id).toList()
        : [...state, id];
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setStringList(_key, next)) {
      throw StateError('Could not save condition choices.');
    }
    state = next;
  }
}

final myConditionsProvider =
    NotifierProvider<MyConditionsNotifier, List<String>>(
      MyConditionsNotifier.new,
    );

/// What the chosen conditions suggest. Read by the log screen, reminders and
/// the report. Suggestions only: nothing is switched on or hidden by it.
final conditionSuggestionsProvider = Provider<ConditionSuggestions>(
  (ref) => ConditionSuggestions.of(ref.watch(myConditionsProvider)),
);

/// The pain diary, newest first.
class PainEntriesNotifier extends Notifier<List<PainEntry>> {
  static const storageKey = 'cyclecare.pain_entries.v1';

  /// Years of flare-ups, bounded so the stored list cannot grow forever.
  static const maxEntries = 500;

  late Future<void> _ready;
  Future<void> _pending = Future.value();

  /// Rows this version cannot read. Written back untouched on every save, so
  /// a damaged or newer row is never deleted by saving something else.
  List<String> _unreadable = const [];

  int get unreadableCount => _unreadable.length;

  @override
  List<PainEntry> build() {
    _ready = _load();
    return const [];
  }

  /// Completes once stored entries are loaded.
  Future<void> ready() => _ready;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = <PainEntry>[];
    final unreadable = <String>[];
    for (final line in prefs.getStringList(storageKey) ?? const <String>[]) {
      try {
        entries.add(
          PainEntry.fromJson(jsonDecode(line) as Map<String, dynamic>),
        );
      } catch (_) {
        unreadable.add(line);
      }
    }
    _unreadable = unreadable;
    state = _sorted(entries);
  }

  List<PainEntry> _sorted(List<PainEntry> entries) =>
      entries..sort((a, b) => b.date.compareTo(a.date));

  Future<void> _mutate(List<PainEntry> Function() change) {
    final task = _pending.then((_) async {
      await _ready;
      final next = change();
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setStringList(storageKey, [
        for (final entry in next) jsonEncode(entry.toJson()),
        ..._unreadable,
      ])) {
        throw StateError('Could not save your pain diary. Please try again.');
      }
      state = next;
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  Future<void> add(PainEntry entry) => _mutate(() {
    if (!entry.isValid) {
      throw ArgumentError('Choose a pain level and a valid activity impact.');
    }
    if (state.length >= maxEntries) {
      throw StateError(
        'The diary is full. Export your records before removing any entries.',
      );
    }
    return _sorted([entry, ...state]);
  });

  /// Records the level after using [remedy] in the entry [id].
  Future<void> rateRelief(String id, String remedy, int after) => _mutate(() {
    if (after < 0 || after > 10) throw ArgumentError('Choose 0 to 10.');
    return [
      for (final entry in state)
        entry.id != id
            ? entry
            : entry.copyWith(
                relief: [
                  for (final use in entry.relief)
                    use.remedy == remedy
                        ? ReliefUse(
                            remedy: remedy,
                            before: use.before,
                            after: after,
                          )
                        : use,
                ],
              ),
    ];
  });

  Future<void> remove(String id) =>
      _mutate(() => state.where((entry) => entry.id != id).toList());
}

final painEntriesProvider =
    NotifierProvider<PainEntriesNotifier, List<PainEntry>>(
      PainEntriesNotifier.new,
    );

/// The diary and the daily log together, one item per day.
final painHistoryProvider = Provider<List<PainDay>>((ref) {
  final logs =
      ref.watch(cycleTrackerControllerProvider).valueOrNull?.logs ?? const [];
  return buildPainHistory(
    ref.watch(painEntriesProvider),
    logs,
    end: ref.watch(todayProvider),
  );
});
