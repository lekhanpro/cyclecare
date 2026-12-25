import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../modes/application/care_reminders.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../domain/birth_control_method.dart';
import '../domain/method_schedule.dart';

/// One schedule per method, so switching methods and back loses nothing.
final methodSchedulesProvider =
    AsyncNotifierProvider<
      MethodSchedulesNotifier,
      Map<BirthControlMethod, MethodSchedule>
    >(MethodSchedulesNotifier.new);

class MethodSchedulesNotifier
    extends AsyncNotifier<Map<BirthControlMethod, MethodSchedule>> {
  static const storageKey = 'cc.bc.schedules.v1';
  static const _store = JsonRecordStore(storageKey);
  static const _reminderSlots = 4;

  @override
  Future<Map<BirthControlMethod, MethodSchedule>> build() async {
    final stored = (await _store.read()).data['methods'];
    if (stored is! Map) return const {};
    return {
      for (final entry in stored.entries)
        if (entry.value case final Map row)
          if (MethodSchedule.fromJson(
                BirthControlMethod.fromName('${entry.key}'),
                row.map((k, v) => MapEntry('$k', v)),
              )
              case final schedule?)
            schedule.method: schedule,
    };
  }

  /// Returns false when a reminder was asked for but could not be set.
  Future<bool> save(MethodSchedule schedule) async {
    final next = {...await future, schedule.method: schedule};
    await _store.write({
      'methods': {for (final s in next.values) s.method.name: s.toJson()},
    });
    state = AsyncData(next);
    return _remind(schedule);
  }

  /// Marks the next thing done and returns the schedule before it, for undo.
  Future<MethodSchedule?> markDone(BirthControlMethod method) async {
    final before = (await future)[method];
    if (before == null) return null;
    await save(before.markDone(ref.read(todayProvider)));
    return before;
  }

  /// Stops reminders for every method except [method].
  Future<void> silenceExcept(BirthControlMethod method) async {
    for (final schedule in (await future).values) {
      if (schedule.method != method) await _cancel(schedule.method);
    }
    final current = (await future)[method];
    if (current != null) await _remind(current);
  }

  Future<bool> _remind(MethodSchedule schedule) async {
    await _cancel(schedule.method);
    if (!schedule.remind) return true;
    final times = schedule.remindersFrom(ref.read(clockProvider)());
    try {
      for (final (i, time) in times.take(_reminderSlots).indexed) {
        final set = await ref
            .read(careRemindersProvider)
            .schedule(
              _id(schedule.method, i),
              when: time,
              // Neutral wording: a lock screen is not a private place.
              title: 'A date you saved is coming up',
              body: 'Open CycleCare to see it.',
            );
        if (!set) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _cancel(BirthControlMethod method) async {
    for (var i = 0; i < _reminderSlots; i++) {
      try {
        await ref.read(careRemindersProvider).cancel(_id(method, i));
      } catch (_) {
        // Nothing was scheduled, or the platform has no scheduler.
      }
    }
  }

  static String _id(BirthControlMethod method, int slot) =>
      'contraception.${method.name}.$slot';
}
