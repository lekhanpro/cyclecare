import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/contraction.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Contraction timer state
//
// Persisted after every change as a versioned JSON envelope, so a contraction
// being timed survives the app being closed or killed. Rows that cannot be
// read are skipped; a value written by a newer app version is left untouched
// and the timer becomes read-only rather than overwriting it.
// ─────────────────────────────────────────────────────────────────────────────

/// Clock used by the timer. Override in tests.
final contractionClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

class ContractionTimerState {
  const ContractionTimerState({
    this.contractions = const [],
    this.storedByNewerVersion = false,
  });

  /// Newest first.
  final List<Contraction> contractions;

  /// True when storage holds data from a newer app version. Changes are
  /// refused so that data is not lost.
  final bool storedByNewerVersion;

  /// The contraction being timed, if any.
  Contraction? get active {
    for (final c in contractions) {
      if (c.inProgress) return c;
    }
    return null;
  }

  bool get isTiming => active != null;

  /// Only what was timed from [start] on, the first day of the pregnancy
  /// going on. Everything when there is none.
  ContractionTimerState from(DateTime? start) => start == null
      ? this
      : ContractionTimerState(
          contractions: [
            for (final c in contractions)
              if (!c.start.isBefore(start)) c,
          ],
          storedByNewerVersion: storedByNewerVersion,
        );

  /// What was timed before [start], kept to be read.
  List<Contraction> before(DateTime? start) => [
    for (final c in contractions)
      if (start != null && c.start.isBefore(start)) c,
  ];

  ContractionStats statsAt(
    DateTime now, {
    Duration window = ContractionStats.defaultWindow,
  }) => ContractionStats.over(contractions, now: now, window: window);
}

class ContractionController extends AsyncNotifier<ContractionTimerState> {
  static const storageKey = 'cyclecare.pregnancy_contractions';
  static const storageVersion = 1;

  var _counter = 0;

  DateTime _now() => ref.read(contractionClockProvider)();

  @override
  Future<ContractionTimerState> build() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(storageKey));
  }

  /// Parses a stored value. Never throws.
  static ContractionTimerState decode(String? raw) {
    if (raw == null || raw.isEmpty) return const ContractionTimerState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const ContractionTimerState();
      final version = decoded['version'];
      if (version is int && version > storageVersion) {
        return const ContractionTimerState(storedByNewerVersion: true);
      }
      final rows = decoded['contractions'];
      if (rows is! List) return const ContractionTimerState();
      final items = [
        for (final row in rows) Contraction.fromJson(row),
      ].whereType<Contraction>().toList();
      return ContractionTimerState(contractions: _sorted(items));
    } catch (_) {
      return const ContractionTimerState();
    }
  }

  static String encode(List<Contraction> contractions) => jsonEncode({
    'version': storageVersion,
    'contractions': [for (final c in contractions) c.toJson()],
  });

  /// Starts timing. A no-op while one is already being timed. One left open
  /// before [from], in an earlier pregnancy, does not count.
  Future<void> start({DateTime? from}) async {
    final current = await future;
    if (current.from(from).isTiming) return;
    final now = _now();
    final id =
        'ctr_${now.microsecondsSinceEpoch.toRadixString(36)}_'
        '${(_counter++).toRadixString(36)}';
    await _write(current, [
      Contraction(id: id, start: now),
      ...current.contractions,
    ]);
  }

  /// Stops the contraction being timed. A no-op when none is.
  Future<void> stop({DateTime? from}) async {
    final current = await future;
    final active = current.from(from).active;
    if (active == null) return;
    var now = _now();
    if (now.isBefore(active.start)) now = active.start;
    await _write(current, [
      for (final c in current.contractions)
        if (c.id == active.id) c.copyWith(end: now) else c,
    ]);
  }

  /// Starts when idle, stops when timing; for a single large button.
  Future<void> toggle({DateTime? from}) async =>
      (await future).from(from).isTiming ? stop(from: from) : start(from: from);

  Future<void> delete(String id) async {
    final current = await future;
    final next = current.contractions.where((c) => c.id != id).toList();
    if (next.length == current.contractions.length) return;
    await _write(current, next);
  }

  /// Removes the saved contractions, or only those since [from].
  Future<void> reset({DateTime? from}) async {
    final current = await future;
    if (current.from(from).contractions.isEmpty) return;
    await _write(current, current.before(from));
  }

  Future<void> _write(
    ContractionTimerState previous,
    List<Contraction> next,
  ) async {
    if (previous.storedByNewerVersion) {
      throw StateError(
        'Contraction timings were saved by a newer version of CycleCare. '
        'Update the app to change them.',
      );
    }
    final updated = ContractionTimerState(contractions: _sorted(next));
    state = AsyncData(updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(
        storageKey,
        encode(updated.contractions),
      );
      if (!saved) throw StateError('CycleCare could not save this timing.');
    } catch (error, stackTrace) {
      if (identical(state.valueOrNull, updated)) state = AsyncData(previous);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  static List<Contraction> _sorted(List<Contraction> items) =>
      [...items]..sort((a, b) => b.start.compareTo(a.start));
}

final contractionControllerProvider =
    AsyncNotifierProvider<ContractionController, ContractionTimerState>(
      ContractionController.new,
    );
