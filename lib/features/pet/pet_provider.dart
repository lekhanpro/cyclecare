import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers/today_provider.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'domain/companion_day.dart';
import 'domain/companion_notes.dart';
import 'domain/companion_record.dart';
import 'domain/found_things.dart';
import 'domain/moments.dart';
import 'pet_models.dart';

/// The companion: who it is, whether it is shown, and what it has found.
final petProvider = AsyncNotifierProvider<CompanionNotifier, CompanionState>(
  CompanionNotifier.new,
);

class CompanionNotifier extends AsyncNotifier<CompanionState> {
  static const _key = 'cc.companion.v2';

  /// The first version. Read once and left as it was, so going back to an
  /// older app still finds its pet.
  static const _oldKey = 'cc.pet.v1';

  /// Where first run said "no companion" before that was part of [_key].
  static const _enabledKey = 'cc.companion.enabled';

  /// A record this version could not read, kept instead of overwritten.
  static const _corruptKey = 'cc.companion.corrupt';

  /// The end of the write queue. Each change is made to the state the one
  /// before it left behind.
  Future<void> _tail = Future.value();

  DateTime get _today => ref.read(todayProvider);

  @override
  Future<CompanionState> build() async {
    // Deleting every record also deletes what says when the app was used.
    ref.listen(cycleTrackerControllerProvider, (before, after) {
      final had = before?.valueOrNull;
      final has = after.valueOrNull;
      if (had == null || has == null) return;
      if (had.logs.isEmpty && had.periods.isEmpty) return;
      if (has.logs.isEmpty && has.periods.isEmpty) {
        unawaited(clearHistory().catchError((Object _) {}));
      }
    });
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    if (stored != null) {
      try {
        return CompanionState.fromJson(jsonDecode(stored));
      } catch (_) {
        await prefs.setString(_corruptKey, stored);
      }
    }
    return _migrate(prefs);
  }

  Future<CompanionState> _migrate(SharedPreferences prefs) async {
    var state = CompanionState(
      visibility: prefs.getBool(_enabledKey) ?? true
          ? CompanionVisibility.show
          : CompanionVisibility.hide,
    );
    final old = prefs.getString(_oldKey);
    if (old != null) {
      try {
        final json = jsonDecode(old) as Map<String, dynamic>;
        final type = PetType.parse(json['type']) ?? PetType.bunny;
        final name = json['name'];
        state = state.copyWith(
          type: type,
          name: name is String && name.trim().isNotEmpty
              ? name
              : type.defaultName,
        );
      } catch (_) {
        await prefs.setString(_corruptKey, old);
      }
    }
    final Set<DateTime> days;
    try {
      final tracker = await ref.read(cycleTrackerControllerProvider.future);
      days = {
        for (final log in tracker.logs)
          if (CompanionRecord.from(log) case final record?) record.date,
      };
    } catch (_) {
      // The records could not be read, so nothing can be counted yet. Not
      // saving means this is tried again at the next start.
      return state;
    }
    final today = _today;
    final earlier = days.where((d) => d.isBefore(today)).length;
    if (old == null && earlier == 0) return state; // Someone new.
    final moments = earlier > maxImportedMoments ? maxImportedMoments : earlier;
    state = state.copyWith(
      since: today,
      importedMoments: moments,
      found: [
        for (final thing in foundThings.take(thingsForMoments(moments)))
          thing.id,
      ],
      // Many people never chose the companion they have. It is asked once.
      introSeen: false,
    );
    try {
      await _write(prefs, state);
    } catch (_) {
      // Shown now, and worked out again next time.
    }
    return state;
  }

  Future<void> _write(SharedPreferences prefs, CompanionState next) async {
    try {
      if (!await prefs.setString(_key, jsonEncode(next.toJson()))) {
        throw StateError('The companion could not be saved');
      }
    } catch (_) {
      // The cache changes before the platform write resolves. Reading storage
      // again keeps a failed change from looking saved.
      await prefs.reload();
      rethrow;
    }
  }

  Future<void> _change(CompanionState Function(CompanionState current) edit) {
    final next = _tail.then((_) async {
      final current = await future;
      final changed = edit(current);
      if (identical(changed, current)) return;
      await _write(await SharedPreferences.getInstance(), changed);
      state = AsyncData(changed);
    });
    _tail = next.catchError((Object _) {});
    return next;
  }

  // ── Who it is ─────────────────────────────────────────────────────────────

  /// Saves the companion picked at first run or in Settings, in one write.
  ///
  /// A null [type], or [hidden], means no companion; the character and its name
  /// are kept in case that changes. Without a [name], a name the person gave
  /// moves along to the new character and a default one does not.
  Future<void> saveCompanionChoice(
    PetType? type, {
    String? name,
    bool hidden = false,
  }) => _change((s) {
    final next = _withType(s, type ?? s.type, name);
    return next.copyWith(
      introSeen: true,
      visibility: type == null || hidden
          ? CompanionVisibility.hide
          : s.visibility == CompanionVisibility.hide
          ? CompanionVisibility.show
          : s.visibility,
    );
  });

  CompanionState _withType(CompanionState s, PetType type, [String? name]) {
    final given = name?.trim() ?? '';
    return s.copyWith(
      type: type,
      name: given.isNotEmpty
          ? given
          : type != s.type && PetType.isDefaultName(s.name)
          ? type.defaultName
          : s.name,
    );
  }

  Future<void> setPetType(PetType type) => _change((s) => _withType(s, type));

  Future<void> setPetName(String name) => _change(
    (s) => s.copyWith(
      name: name.trim().isEmpty ? s.type.defaultName : name.trim(),
    ),
  );

  Future<void> setVisibility(CompanionVisibility value) =>
      _change((s) => s.copyWith(visibility: value));

  Future<void> setMotion(CompanionMotion value) =>
      _change((s) => s.copyWith(motion: value));

  Future<void> setNotesEnabled(bool value) =>
      _change((s) => s.copyWith(notesEnabled: value));

  Future<void> finishIntro() =>
      _change((s) => s.introSeen ? s : s.copyWith(introSeen: true));

  // ── Being there ───────────────────────────────────────────────────────────

  /// The Care tab came into view. Remembers what was shown today, and lets the
  /// companion bring back the next thing when one is due.
  Future<void> visit(CompanionDay day) => _change((s) {
    final today = dayKey(day.today);
    final note = buildNote(day, s);
    final thing = smallThingToday(day, s);
    final sameDay = s.questDay == today;
    final next = s.copyWith(
      lastVisit: today,
      noteHistory: note == null || note.rule == NoteRule.idle
          ? s.noteHistory
          : {...s.noteHistory, note.rule.name: today},
      questDay: today,
      questShown: [
        if (sameDay) ...s.questShown,
        if (thing != null && !(sameDay && s.questShown.contains(thing.id)))
          thing.id,
      ],
      questHistory: thing == null
          ? s.questHistory
          : {...s.questHistory, thing.id: today},
      questDone: sameDay && s.questDone,
      // Nothing is brought to someone who has just lost something.
      pendingFind: day.loss
          ? s.pendingFind
          : dueFind(s, day.records.values)?.id,
    );
    return jsonEncode(next.toJson()) == jsonEncode(s.toJson()) ? s : next;
  });

  /// The note was read somewhere else, on the Home card.
  Future<void> noteShown(CompanionDay day, CompanionNote note) => _change((s) {
    final today = dayKey(day.today);
    if (note.rule == NoteRule.idle || s.noteHistory[note.rule.name] == today) {
      return s;
    }
    return s.copyWith(noteHistory: {...s.noteHistory, note.rule.name: today});
  });

  Future<void> anotherSmallThing(CompanionDay day) => _change((s) {
    final now = smallThingToday(day, s);
    final next = nextSmallThing(day, s);
    if (now == null || next == null) return s;
    final today = dayKey(day.today);
    return s.copyWith(
      questDay: today,
      questShown: [
        if (s.questDay == today && s.questShown.isNotEmpty)
          ...s.questShown
        else
          now.id,
        next.id,
      ],
      questHistory: {...s.questHistory, now.id: today, next.id: today},
    );
  });

  Future<void> didSmallThing(CompanionDay day) => _change((s) {
    final today = dayKey(day.today);
    return _withBonus(
      s,
      today,
      CompanionState.smallThingBit,
    ).copyWith(questDay: today, questDone: true);
  });

  /// A breathing session of half a minute or more.
  Future<void> breathed() =>
      _change((s) => _withBonus(s, dayKey(_today), CompanionState.breathBit));

  CompanionState _withBonus(CompanionState s, String day, int bit) =>
      s.copyWith(bonus: {...s.bonus, day: (s.bonus[day] ?? 0) | bit});

  // ── Found things ──────────────────────────────────────────────────────────

  Future<void> keepFind() => _change((s) {
    final id = s.pendingFind;
    if (id == null) return s;
    return s.copyWith(
      pendingFind: null,
      found: [...s.found, if (!s.found.contains(id)) id],
    );
  });

  /// Puts a found thing in a garden [slot], taking it from where it was and
  /// swapping out whatever stood there.
  Future<void> place(String id, int slot) => _change((s) {
    if (!s.found.contains(id) ||
        slot < 0 ||
        slot >= CompanionState.gardenSlots) {
      return s;
    }
    return s.copyWith(
      placed: {
        for (final e in s.placed.entries)
          if (e.value != id && e.key != slot) e.key: e.value,
        slot: id,
      },
    );
  });

  Future<void> putAway(String id) => _change(
    (s) => s.copyWith(
      placed: {
        for (final e in s.placed.entries)
          if (e.value != id) e.key: e.value,
      },
    ),
  );

  // ── Clearing ──────────────────────────────────────────────────────────────

  /// Empties the shelf and the garden's six places, and starts finding again
  /// from the beginning. Records are not touched.
  Future<void> resetGardenView() async {
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    final records = [
      for (final log in tracker.logs)
        if (CompanionRecord.from(log) case final record?) record,
    ];
    await _change(
      (s) => s.copyWith(
        found: const [],
        placed: const {},
        pendingFind: null,
        importedMoments: s.importedMoments - totalMoments(s, records),
      ),
    );
  }

  /// Forgets every date: visits, notes shown, breathing and small things.
  /// Called when the tracking records are deleted.
  Future<void> clearHistory() => _change(
    (s) => s.withoutHistory(
      _today,
      moments: momentsForThings(
        s.found.length + (s.pendingFind == null ? 0 : 1),
      ),
    ),
  );
}
