import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/storage/erase_hooks.dart';
import '../../../core/utils/calendar_day.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../data/health_connect_bridge.dart';
import '../data/phone_store.dart';
import '../domain/phone_days.dart';
import '../domain/phone_export.dart';
import '../domain/phone_merge.dart';
import '../domain/phone_record.dart';

/// Named when an erase could not take these out.
const String healthConnectCopies = 'Copies in Health Connect';

/// Everything the screens show about Health Connect.
class PhoneState {
  const PhoneState({
    this.settings = const PhoneSettings(),
    this.records = const {},
    this.marks = const {},
    this.steps = const {},
    this.access,
    this.refused = const {},
    this.refusedWrites = const {},
    this.failed = false,
    this.busy = false,
  });

  final PhoneSettings settings;
  final Map<String, PhoneRecord> records;
  final Map<String, PhoneMark> marks;

  /// By [dayKey].
  final Map<String, PhoneSteps> steps;

  /// Null until it was asked. Nothing is asked while every switch is off,
  /// except on the page itself.
  final PhoneAccess? access;

  /// Switched on here, and no longer allowed in Health Connect.
  final Set<PhoneType> refused;
  final Set<PhoneWrite> refusedWrites;

  /// The last reading did not finish. What was read before is still here.
  final bool failed;
  final bool busy;

  /// Whether there is anything to forget.
  bool get hasRead =>
      records.isNotEmpty ||
      steps.isNotEmpty ||
      marks.values.any((mark) => !mark.theirs);

  PhoneState copyWith({
    PhoneSettings? settings,
    Map<String, PhoneRecord>? records,
    Map<String, PhoneMark>? marks,
    Map<String, PhoneSteps>? steps,
    PhoneAccess? access,
    Set<PhoneType>? refused,
    Set<PhoneWrite>? refusedWrites,
    bool? failed,
    bool? busy,
  }) => PhoneState(
    settings: settings ?? this.settings,
    records: records ?? this.records,
    marks: marks ?? this.marks,
    steps: steps ?? this.steps,
    access: access ?? this.access,
    refused: refused ?? this.refused,
    refusedWrites: refusedWrites ?? this.refusedWrites,
    failed: failed ?? this.failed,
    busy: busy ?? this.busy,
  );
}

final healthConnectProvider =
    AsyncNotifierProvider<HealthConnectController, PhoneState>(
      HealthConnectController.new,
    );

/// Reads when the app opens and when it comes back to the front. Watched once,
/// at the top of the app. Does nothing while every switch is off, and never
/// runs in the background.
final healthConnectLifecycleProvider = Provider<void>((ref) {
  var open = true;
  void read() {
    if (!open) return;
    unawaited(ref.read(healthConnectProvider.notifier).refresh(quiet: true));
  }

  final observer = _Observer(read);
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() {
    open = false;
    WidgetsBinding.instance.removeObserver(observer);
  });
  Future.microtask(read);
});

class _Observer with WidgetsBindingObserver {
  _Observer(this.onResumed);
  final VoidCallback onResumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResumed();
  }
}

class HealthConnectController extends AsyncNotifier<PhoneState> {
  /// How far back a first reading goes. Health Connect allows no more without a
  /// further permission, which this app does not ask for.
  static const int firstDays = 30;

  /// A reading started by coming back to the app waits this long after the last.
  static const Duration quietFor = Duration(minutes: 1);

  /// Every reading and writing waits for the one before it.
  Future<void> _tail = Future.value();
  DateTime? _tried;
  bool _alive = false;
  bool _pushAgain = false;

  PhoneBridge get _bridge => ref.read(phoneBridgeProvider);
  DateTime _now() => ref.read(clockProvider)();
  PhoneState get _state => state.valueOrNull ?? const PhoneState();

  @override
  Future<PhoneState> build() async {
    _alive = true;
    ref.onDispose(() => _alive = false);
    final store = await _store();
    ref.listen(cycleTrackerControllerProvider, (before, after) {
      final old = before?.valueOrNull, now = after.valueOrNull;
      if (now == null ||
          (identical(old?.logs, now.logs) &&
              identical(old?.periods, now.periods))) {
        return;
      }
      unawaited(_recordsChanged(now));
    });
    final settings = store.settings();
    _eraseHook(settings);
    return PhoneState(
      settings: settings,
      records: store.records(),
      marks: store.marks(),
      steps: store.steps(),
    );
  }

  static Future<PhoneStore> _store() async =>
      PhoneStore(await SharedPreferences.getInstance());

  Future<T> _enqueue<T>(Future<T> Function() work) async {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    await previous;
    try {
      return await work();
    } finally {
      done.complete();
    }
  }

  void _show(PhoneState next) {
    if (_alive) state = AsyncData(next);
  }

  Future<void> _saveSettings(PhoneSettings settings) async {
    await (await _store()).saveSettings(settings);
    _eraseHook(settings);
    _show(_state.copyWith(settings: settings));
  }

  /// "Erase everything" also takes out the copies made in Health Connect.
  void _eraseHook(PhoneSettings settings) {
    const name = healthConnectCopies;
    if (settings.written.isEmpty) {
      EraseHooks.unregister(name);
      return;
    }
    final bridge = _bridge;
    final types = {
      for (final id in settings.written.keys)
        if (kindOfEntry(id) case final kind?) ?writeOfKind(kind),
    };
    EraseHooks.register(name, () async {
      for (final type in types) {
        await bridge.removeAll(type);
      }
    });
  }

  // ── Switches ──────────────────────────────────────────────────────────────

  /// Asks whether this phone has Health Connect. For the page and for the row
  /// that leads to it.
  Future<PhoneAccess> look() async {
    await future;
    final access = await _bridge.access();
    var next = _state.copyWith(access: access);
    if (access == PhoneAccess.ready && next.settings.isOn) {
      try {
        next = _withRefused(next, await _bridge.granted());
      } on PhoneException {
        // Shown by the next reading.
      }
    }
    _show(next);
    return access;
  }

  static PhoneState _withRefused(PhoneState state, Set<String> granted) =>
      state.copyWith(
        refused: {
          for (final type in state.settings.reading.keys)
            if (!granted.contains(type.permission)) type,
        },
        refusedWrites: {
          for (final type in state.settings.writing)
            if (!granted.contains(type.permission)) type,
        },
      );

  /// Turns reading [type] on or off. Asks for its permission, and only its. On
  /// false nothing was switched on.
  Future<bool> setReading(PhoneType type, bool on) async {
    await future;
    if (on && !await _allowed(type.permission)) return false;
    await _enqueue(() async {
      final settings = _state.settings;
      await _saveSettings(
        settings.copyWith(
          reading: {
            for (final MapEntry(:key, :value) in settings.reading.entries)
              if (key != type) key: value,
            if (on)
              type: (
                since: addCalendarDays(calendarDay(_now()), -firstDays),
                token: null,
              ),
          },
        ),
      );
      _show(_state.copyWith(refused: {..._state.refused}..remove(type)));
    });
    if (on) await refresh();
    return true;
  }

  /// Turns writing [type] on or off. What was written stays until
  /// [removeWritten].
  Future<bool> setWriting(PhoneWrite type, bool on) async {
    await future;
    if (on && !await _allowed(type.permission)) return false;
    await _enqueue(() async {
      final settings = _state.settings;
      await _saveSettings(
        settings.copyWith(
          writing: {
            for (final other in settings.writing)
              if (other != type) other,
            if (on) type,
          },
        ),
      );
      _show(
        _state.copyWith(refusedWrites: {..._state.refusedWrites}..remove(type)),
      );
      await _push();
    });
    return true;
  }

  Future<bool> _allowed(String permission) async {
    try {
      if ((await _bridge.granted()).contains(permission)) return true;
      return (await _bridge.request({permission})).contains(permission);
    } on PhoneException {
      return false;
    }
  }

  // ── Reading ───────────────────────────────────────────────────────────────

  /// Reads what changed and writes what is new. [quiet] readings, the ones
  /// nobody asked for, are skipped shortly after another. False when Health
  /// Connect did not answer; nothing is lost by that.
  Future<bool> refresh({bool quiet = false}) async {
    try {
      final current = await future;
      if (!current.settings.isOn) return true;
      final tried = _tried;
      if (quiet && tried != null && _now().difference(tried) < quietFor) {
        return true;
      }
      return await _enqueue(_read);
    } catch (_) {
      // Storage that cannot be read is reported by the screens it belongs to.
      return false;
    }
  }

  Future<bool> _read() async {
    if (!_alive || !_state.settings.isOn) return true;
    // Nobody can see the log yet, and there may be none.
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    if (!tracker.preferences.onboardingCompleted) return true;
    _tried = _now();
    _show(_state.copyWith(busy: true));
    var whole = true;
    try {
      final access = await _bridge.access();
      _show(_state.copyWith(access: access));
      if (access != PhoneAccess.ready) return whole = false;
      final granted = await _bridge.granted();
      _show(_withRefused(_state, granted));
      final package = await _bridge.package();

      final store = await _store();
      var reading = {..._state.settings.reading};
      final records = {..._state.records};
      final steps = {..._state.steps};
      for (final MapEntry(key: type, value: place)
          in _state.settings.reading.entries) {
        if (!granted.contains(type.permission)) continue;
        try {
          if (type == PhoneType.steps) {
            await _readSteps(steps, place.since);
          } else {
            final token = await _readType(records, type, place, package);
            reading = {...reading, type: (since: place.since, token: token)};
          }
        } on PhoneException catch (error) {
          // One that fails does not stop the others.
          whole = false;
          if (error.problem == PhoneProblem.permission) {
            _show(_state.copyWith(refused: {..._state.refused, type}));
          }
        }
      }
      // The tokens last: cut short before that, the same changes are read
      // again, and a record keeps its id.
      await store.saveRecords(records);
      await store.saveSteps(steps);
      _show(_state.copyWith(records: records, steps: steps));
      await _merge(PhoneDays.of(records.values, today: ref.read(todayProvider)));
      await _saveSettings(
        _state.settings.copyWith(
          reading: reading,
          lastRead: whole ? _now() : null,
        ),
      );
      await _push();
      return whole;
    } on PhoneException {
      return whole = false;
    } finally {
      _show(_state.copyWith(busy: false, failed: !whole));
    }
  }

  /// Brings the records of [type] up to date and returns the next token.
  Future<String> _readType(
    Map<String, PhoneRecord> records,
    PhoneType type,
    ({DateTime since, String? token}) place,
    String package,
  ) async {
    void apply(PhoneChanges changes) {
      for (final id in changes.deleted) {
        records.remove(id);
      }
      for (final record in changes.upserted) {
        // The type is checked because a token could outlive a switch.
        if (record.kind.type == type && !record.isOwn(package)) {
          records[record.id] = record;
        }
      }
    }

    if (place.token case final token?) {
      try {
        final changes = await _bridge.changes(type, token);
        if (!changes.expired) {
          apply(changes);
          return changes.token;
        }
      } on PhoneException catch (error) {
        // A Health Connect that was reset does not know the token any more. If
        // it is something else, reading from the start fails as well.
        if (error.problem == PhoneProblem.permission) rethrow;
      }
    }
    final all = await _bridge.read(type, place.since);
    // Gone from what can surely be read again means deleted. Older records may
    // only be out of reach, so they stay.
    final sure = addCalendarDays(
      calendarDay(_now()),
      1 - firstDays,
    ).millisecondsSinceEpoch;
    final there = {for (final record in all.upserted) record.id};
    records.removeWhere(
      (id, record) =>
          record.kind.type == type &&
          record.start >= sure &&
          !there.contains(id),
    );
    apply(all);
    return all.token;
  }

  Future<void> _readSteps(Map<String, PhoneSteps> steps, DateTime since) async {
    final today = calendarDay(_now());
    final sure = addCalendarDays(today, 1 - firstDays);
    final last = _state.settings.lastRead;
    var from = last != null && calendarDay(last).isBefore(sure)
        ? calendarDay(last)
        : sure;
    if (from.isBefore(since)) from = since;
    final read = await _bridge.steps(from, today);
    for (final day in calendarDayRange(sure, today)) {
      steps.remove(dayKey(day));
    }
    steps.addAll({
      for (final MapEntry(:key, :value) in read.entries)
        if (value.count > 0) key: value,
    });
  }

  /// Puts [days] into the log, as one change.
  Future<void> _merge(PhoneDays days, {bool forgetting = false}) async {
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    final stage = await ref.read(bleedingContextProvider.future);
    PhoneMerge plan(
      List<DailyLog> logs,
      List<CycleEvent> periods,
      TrackingGoal goal,
    ) => mergePhoneDays(
      days,
      logs: logs,
      periods: periods,
      marks: _state.marks,
      today: ref.read(todayProvider),
      readsPeriods:
          forgetting ||
          (stage == BleedingContext.cycle && goal != TrackingGoal.pregnancy),
    );

    final expected = plan(
      tracker.logs,
      tracker.periods,
      tracker.preferences.goal,
    );
    if (!expected.logsChanged &&
        !expected.periodsChanged &&
        !expected.marksChanged) {
      return;
    }
    await ref.read(cycleTrackerControllerProvider.notifier).transact((
      repository,
    ) async {
      // Again, on what is stored now: something may have been logged since.
      final merge = plan(
        repository.loadLogs(),
        repository.loadPeriods(),
        repository.loadPreferences().goal,
      );
      // The marks first, so a value is never in the log without its source.
      await _saveMarks(merge.marks);
      if (merge.logsChanged) await repository.saveLogs(merge.logs);
      if (merge.periodsChanged) await repository.savePeriods(merge.periods);
    });
  }

  /// Shown first: an edit noticed a moment later starts from these.
  Future<void> _saveMarks(Map<String, PhoneMark> marks) async {
    _show(_state.copyWith(marks: marks));
    await (await _store()).saveMarks(marks);
  }

  // ── After an edit ─────────────────────────────────────────────────────────

  /// Compares at once, before anything else is read into the log.
  Future<void> _recordsChanged(CycleTrackerState now) async {
    if (!state.hasValue) return;
    try {
      final noticed = noticeEdits(
        _state.marks,
        logs: now.logs,
        periods: now.periods,
      );
      if (noticed != null) await _saveMarks(noticed);
      if (_state.settings.writing.isEmpty || _pushAgain) return;
      // Several edits while one is on its way are written together.
      _pushAgain = true;
      await _enqueue(() {
        _pushAgain = false;
        return _push();
      });
    } catch (_) {
      // Written with the next reading.
    }
  }

  // ── Writing ───────────────────────────────────────────────────────────────

  /// Makes Health Connect hold the person's own records as they are now. What
  /// could not be written is tried again next time.
  Future<void> _push() async {
    if (!_alive) return;
    final on = _state.settings.writing.difference(_state.refusedWrites);
    if (on.isEmpty) return;
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    final now = _now();
    final entries = phoneEntries(
      on,
      logs: tracker.logs,
      periods: tracker.periods,
      marks: _state.marks,
      now: now,
    );
    final written = {..._state.settings.written};
    final fresh = [
      for (final entry in entries)
        if (written[entry.id] != entry.stamp) entry,
    ];
    final wanted = {for (final entry in entries) entry.id};
    final gone = <PhoneKind, List<String>>{};
    for (final id in written.keys) {
      if (wanted.contains(id)) continue;
      final kind = kindOfEntry(id);
      if (kind != null && on.contains(writeOfKind(kind))) {
        (gone[kind] ??= []).add(id);
      }
    }
    if (fresh.isEmpty && gone.isEmpty) return;
    try {
      for (final MapEntry(key: kind, value: ids) in gone.entries) {
        await _bridge.remove(kind, ids);
        ids.forEach(written.remove);
      }
      // Health Connect takes up to a thousand at once.
      for (var i = 0; i < fresh.length; i += 500) {
        final part = fresh.skip(i).take(500).toList();
        await _bridge.write(part, now.millisecondsSinceEpoch);
        written.addAll({for (final entry in part) entry.id: entry.stamp});
      }
    } on PhoneException catch (error) {
      if (error.problem == PhoneProblem.permission) {
        try {
          _show(_withRefused(_state, await _bridge.granted()));
        } on PhoneException {
          // Asked again with the next reading.
        }
      }
    } finally {
      await _saveSettings(_state.settings.copyWith(written: written));
    }
  }

  /// Takes everything CycleCare wrote out of Health Connect again and stops
  /// writing. False when Health Connect did not allow it.
  Future<bool> removeWritten() async {
    await future;
    return _enqueue(() async {
      final types = {
        ..._state.settings.writing,
        for (final id in _state.settings.written.keys)
          if (kindOfEntry(id) case final kind?) ?writeOfKind(kind),
      };
      await _saveSettings(_state.settings.copyWith(writing: const {}));
      try {
        for (final type in types) {
          await _bridge.removeAll(type);
          await _saveSettings(
            _state.settings.copyWith(
              written: {
                for (final MapEntry(:key, :value)
                    in _state.settings.written.entries)
                  if (kindOfEntry(key) case final kind?
                      when writeOfKind(kind) != type)
                    key: value,
              },
            ),
          );
        }
        return true;
      } on PhoneException {
        return false;
      }
    });
  }

  // ── Forgetting ────────────────────────────────────────────────────────────

  /// Takes out everything that was read, from the log too, and turns reading
  /// off. What the person typed or changed stays. The answer undoes it.
  Future<Future<void> Function()> forget() async {
    await future;
    return _enqueue(() async {
      final before = _state;
      await _merge(const PhoneDays(), forgetting: true);
      final store = await _store();
      await store.saveRecords(const {});
      await store.saveSteps(const {});
      _show(_state.copyWith(records: const {}, steps: const {}));
      await _saveSettings(_state.settings.copyWith(reading: const {}));
      return () => _enqueue(() => _remember(before));
    });
  }

  Future<void> _remember(PhoneState before) async {
    final store = await _store();
    await store.saveRecords(before.records);
    await store.saveSteps(before.steps);
    _show(_state.copyWith(records: before.records, steps: before.steps));
    await _saveSettings(
      _state.settings.copyWith(reading: before.settings.reading),
    );
    await _merge(
      PhoneDays.of(before.records.values, today: ref.read(todayProvider)),
    );
  }
}

/// What the phone says about one day that is worth showing beside the log, each
/// with its source. Null when there is nothing.
class PhoneDay {
  const PhoneDay({
    this.read = const {},
    this.steps,
    this.bodyTemperature,
    this.sexualActivity,
    this.period,
  });

  /// Fields of the log that hold what was read, and not something typed.
  final Map<String, PhoneMark> read;
  final PhoneSteps? steps;
  final PhoneValue? bodyTemperature;
  final PhoneValue? sexualActivity;

  /// The source of the period this day is in, when that was read.
  final String? period;

  bool get isEmpty =>
      read.isEmpty &&
      steps == null &&
      bodyTemperature == null &&
      sexualActivity == null &&
      period == null;
}

/// The records by day, worked out once.
final phoneDaysProvider = Provider<PhoneDays>((ref) {
  final records = ref.watch(
    healthConnectProvider.select((s) => s.valueOrNull?.records),
  );
  return records == null || records.isEmpty
      ? const PhoneDays()
      : PhoneDays.of(records.values);
});

/// The app each number of the log was read from, by field.
final phoneSourcesProvider = Provider.family<Map<String, String>, DateTime>((
  ref,
  day,
) {
  final read = ref.watch(phoneDayProvider(calendarDay(day))).read;
  return {
    for (final MapEntry(:key, :value) in read.entries)
      key == 'exercise' ? 'exerciseMinutes' : key: value.source,
  };
});

final phoneDayProvider = Provider.family<PhoneDay, DateTime>((ref, day) {
  final phone = ref.watch(healthConnectProvider).valueOrNull;
  if (phone == null || !phone.hasRead) return const PhoneDay();
  final days = ref.watch(phoneDaysProvider);
  final period = ref
      .watch(cycleTrackerControllerProvider)
      .valueOrNull
      ?.periodFor(day);
  final mark = period == null ? null : phone.marks[periodMark(period.id)];
  final key = dayKey(day);
  return PhoneDay(
    read: {
      for (final field in phoneFields)
        if (phone.marks[fieldMark(day, field)] case final mark?
            when !mark.theirs)
          field: mark,
    },
    steps: phone.steps[key],
    bodyTemperature: days.bodyTemperature[key],
    sexualActivity: days.sexualActivity[key],
    period: mark == null || mark.theirs ? null : mark.source,
  );
});
