import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/services/notification_access.dart';
import '../../../core/services/notification_actions.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/calendar_day.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../birth_control/application/method_schedule_controller.dart';
import '../../birth_control/domain/birth_control_method.dart';
import '../../birth_control/domain/method_schedule.dart';
import '../../health/application/medicine_controller.dart'
    show medicineDaysProvider;
import '../../pregnancy/pregnancy_screen.dart' show pregnancyProvider;
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Reminders state
//
// Everything routes through NotificationService, which owns persistence and
// scheduling. Saving reschedules, so what is stored and what the phone will
// post cannot drift apart. The schedule is also renewed whenever something it
// depends on changes: a period, a life stage, a prediction switch, a recorded
// pill, the day, or the time zone.
// ─────────────────────────────────────────────────────────────────────────────

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

final reminderInboxProvider = Provider<ReminderInbox>((ref) => ReminderInbox());

/// What reminders may use right now. [estimatePolicyProvider] alone decides
/// whether an estimate counts.
final reminderFactsProvider = Provider<ReminderFacts>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  final today = ref.watch(todayProvider);
  final checkIns = ref.watch(birthControlCheckInsProvider);
  final schedules = ref.watch(methodSchedulesProvider).valueOrNull ?? const {};
  final pack = ref.watch(pillPackProvider);
  final latest = tracker?.periods
      .where((p) => !p.startDate.isAfter(today))
      .fold<DateTime?>(
        null,
        (best, p) =>
            best == null || p.startDate.isAfter(best) ? p.startDate : best,
      );
  final open =
      latest != null &&
      tracker!.periods.any((p) => p.startDate == latest && p.endDate == null);
  return ReminderFacts(
    prediction: tracker?.prediction,
    policy: ref.watch(estimatePolicyProvider),
    showOvulation: ref.watch(
      appSettingsSyncProvider.select((s) => s.showOvulation),
    ),
    openPeriodStart: open ? latest : null,
    pillTakenToday: checkIns[bcDateKey(today)] == true,
    scheduledElsewhere: {
      for (final method in schedules.keys)
        if (_reminderTypeOf(method) case final type?) type,
    },
    isPillBreakDay: !pack.isConfigured
        ? null
        : (day) {
            final position = pack.dayOfPack(day);
            return position != null && pack.isBreakDay(position);
          },
  );
});

ReminderType? _reminderTypeOf(BirthControlMethod method) => switch (method) {
  BirthControlMethod.patch => ReminderType.patchReminder,
  BirthControlMethod.ring => ReminderType.ringReminder,
  BirthControlMethod.injection => ReminderType.injectionReminder,
  _ => null,
};

/// Result of flipping a reminder. A reminder never turns on while the phone
/// would throw it away.
enum ReminderSwitch { on, off, blocked }

class RemindersController extends AsyncNotifier<List<Reminder>> {
  NotificationService get _service => ref.read(notificationServiceProvider);

  Future<void> _pending = Future.value();
  Future<void> Function()? _failedOperation;
  bool _refreshQueued = false;

  @override
  Future<List<Reminder>> build() async {
    final lifecycle = AppLifecycleListener(
      onResume: () {
        _refreshSoon();
        unawaited(fileDoneTaps());
      },
    );
    ref.onDispose(lifecycle.dispose);

    final reminders = await _load();
    await _carryOverMethodReminders(reminders);
    final facts = await _facts();
    ref.read(reminderScheduleReportProvider.notifier).state = await _service
        .reschedule(reminders, facts: facts);
    ref.listen(reminderFactsProvider, (_, __) => _refreshSoon());
    // After, not before: reading the notes must never hold up the reminders.
    unawaited(Future<void>.microtask(fileDoneTaps));
    return reminders;
  }

  Future<List<Reminder>> _load() async {
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    return _service.loadReminders(preferences: tracker.preferences);
  }

  /// Patch, ring and injection dates live on the birth control schedule. A
  /// reminder an older version stored for one of them, switched on with a date
  /// and with no schedule yet, becomes that schedule once; after that the
  /// schedule decides and the old reminder stays stored but quiet.
  Future<void> _carryOverMethodReminders(List<Reminder> reminders) async {
    final schedules = await ref.read(methodSchedulesProvider.future);
    for (final reminder in reminders) {
      final (method, interval, withBreak) = switch (reminder.type) {
        ReminderType.patchReminder => (
          BirthControlMethod.patch,
          const MethodInterval.weeks(1),
          true,
        ),
        ReminderType.ringReminder => (
          BirthControlMethod.ring,
          const MethodInterval.weeks(3),
          true,
        ),
        ReminderType.injectionReminder => (
          BirthControlMethod.injection,
          _nearestInjection(reminder.everyDays ?? 91),
          false,
        ),
        _ => (null, null, false),
      };
      final start = reminder.startDate;
      if (method == null ||
          interval == null ||
          !reminder.enabled ||
          start == null ||
          schedules.containsKey(method)) {
        continue;
      }
      await ref
          .read(methodSchedulesProvider.notifier)
          .save(
            MethodSchedule(
              method: method,
              start: calendarDay(start),
              interval: interval,
              withBreak: withBreak,
              remind: true,
            ),
          );
    }
  }

  static MethodInterval _nearestInjection(int days) {
    final options = MethodSchedule.optionsFor(BirthControlMethod.injection);
    return options.reduce(
      (a, b) =>
          (a.count * 7 - days).abs() <= (b.count * 7 - days).abs() ? a : b,
    );
  }

  /// The policy is permissive until its sources have loaded, so all of them
  /// are awaited before anything is scheduled from it.
  Future<ReminderFacts> _facts() async {
    await ref.read(cycleTrackerControllerProvider.future);
    await Future.wait<Object?>([
      ref.read(appSettingsProvider.future),
      ref.read(pregnancyProvider.future),
      ref.read(postpartumProvider.future),
      ref.read(birthControlProvider.future),
      ref.read(methodSchedulesProvider.future),
    ]);
    return ref.read(reminderFactsProvider);
  }

  /// Several sources often change together; they share one reschedule.
  void _refreshSoon() {
    if (_refreshQueued) return;
    _refreshQueued = true;
    refreshSchedule().catchError((Object _) {});
  }

  /// Edits are serialized so rapid toggles never overwrite another change.
  Future<T> _serialize<T>(Future<T> Function() operation) {
    final task = _pending.then((_) async {
      try {
        final result = await operation();
        _failedOperation = null;
        ref.read(reminderSaveErrorProvider.notifier).state = null;
        return result;
      } catch (_) {
        _failedOperation = operation;
        ref.read(reminderSaveErrorProvider.notifier).state =
            'Could not save that change. Your previous reminders are still shown.';
        rethrow;
      }
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  Future<void> _commit(List<Reminder> reminders) async {
    final report = await _service.saveReminders(
      reminders,
      facts: await _facts(),
    );
    state = AsyncData(reminders);
    ref.read(reminderScheduleReportProvider.notifier).state = report;
  }

  Future<void> _change(Reminder Function(Reminder) edit, String id) =>
      _serialize(() async {
        final current = await future;
        await _commit([
          for (final reminder in current)
            if (reminder.id == id) edit(reminder) else reminder,
        ]);
      });

  Future<void> refreshSchedule() => _serialize(() async {
    _refreshQueued = false;
    final reminders = await _load();
    await _carryOverMethodReminders(reminders);
    final facts = await _facts();
    final report = await _service.reschedule(reminders, facts: facts);
    state = AsyncData(reminders);
    ref.read(reminderScheduleReportProvider.notifier).state = report;
  });

  Future<void> retryLastEdit() async {
    final operation = _failedOperation;
    if (operation != null) await _serialize(operation);
  }

  // ── Permission ─────────────────────────────────────────────────────────────

  /// Asks for notification access if it is still possible. True when CycleCare
  /// may post, or when the platform has no such switch.
  Future<bool> ensurePermission() async {
    var env = await _service.environment();
    if (env.blocked || env.canRequest) env = await _service.requestPermission();
    return !env.blocked && !env.canRequest;
  }

  Future<void> requestPermission() async {
    await _service.requestPermission();
    await refreshSchedule();
  }

  Future<void> requestExactAlarms() async {
    await _service.requestExactAlarms();
    await refreshSchedule();
  }

  Future<bool> openSystemSettings() => _service.openSystemSettings();

  // ── Edits ──────────────────────────────────────────────────────────────────

  Future<ReminderSwitch> setEnabled(String id, bool enabled) async {
    if (enabled && !await ensurePermission()) {
      await refreshSchedule();
      return ReminderSwitch.blocked;
    }
    await _change((r) => r.copyWith(enabled: enabled), id);
    return enabled ? ReminderSwitch.on : ReminderSwitch.off;
  }

  Future<void> setTime(String id, int hour, int minute) =>
      _change((r) => r.copyWith(hour: hour, minute: minute), id);

  Future<void> updateReminder(Reminder reminder) =>
      _change((_) => reminder, reminder.id);

  /// Adds a reminder the person named, a medicine or anything else.
  Future<void> add(Reminder reminder) =>
      _serialize(() async => _commit([...await future, reminder]));

  Future<void> remove(String id) => _serialize(() async {
    final current = await future;
    await _commit(current.where((reminder) => reminder.id != id).toList());
  });

  Future<TestNotificationReport> sendTestNotification() => _service.sendTest();

  // ── Taken, from the notification ───────────────────────────────────────────

  /// Files what was ticked off from notifications while the app was away.
  Future<void> fileDoneTaps() async {
    try {
      await ref.read(reminderInboxProvider).drain(markDone);
    } catch (_) {
      // The notes stay where they are and are tried again next time.
    }
  }

  /// Records that a reminder was acted on at [done].at.
  Future<void> markDone(ReminderDone done) async {
    final reminder = (await _load())
        .where((r) => r.id == done.reminderId)
        .firstOrNull;
    if (reminder == null) return;

    // A 23:30 pill ticked off at 00:10 belongs to the day it was due.
    final tapped = calendarDay(done.at);
    final due = DateTime(
      tapped.year,
      tapped.month,
      tapped.day,
      reminder.hour,
      reminder.minute,
    );
    final day = done.at.isBefore(due) ? addCalendarDays(tapped, -1) : tapped;

    if (reminder.type == ReminderType.pillReminder) {
      await ref
          .read(birthControlProvider.notifier)
          .recordDay(day, CheckInStatus.taken);
      return;
    }
    if (reminder.type == ReminderType.medicationReminder) {
      // The medicine record is what Today, the report and a backup read.
      await ref
          .read(medicineDaysProvider.notifier)
          .takenFromReminder(reminder, day);
    }
    await ref.read(reminderHistoryProvider.notifier).record(reminder.id, day);
    final scheduled = switch (reminder.type) {
      ReminderType.patchReminder => BirthControlMethod.patch,
      ReminderType.ringReminder => BirthControlMethod.ring,
      ReminderType.injectionReminder => BirthControlMethod.injection,
      _ => null,
    };
    if (scheduled != null) {
      // The schedule is the one source: it moves on too.
      await ref.read(methodSchedulesProvider.notifier).markDone(scheduled);
    }
    if (reminder.type == ReminderType.injectionReminder) {
      await _change((r) => r.copyWith(startDate: day), reminder.id);
    }
  }
}

final remindersControllerProvider =
    AsyncNotifierProvider<RemindersController, List<Reminder>>(
      RemindersController.new,
    );

final reminderScheduleReportProvider = StateProvider<ReminderScheduleReport>(
  (ref) => const ReminderScheduleReport.none(),
);

final reminderSaveErrorProvider = StateProvider<String?>((ref) => null);

/// Discretion and quiet hours, shared by every reminder.
class ReminderSettingsController extends AsyncNotifier<ReminderSettings> {
  @override
  Future<ReminderSettings> build() =>
      ref.read(notificationServiceProvider).loadSettings();

  Future<void> save(ReminderSettings next) async {
    await future; // A load still running would overwrite this.
    await ref.read(notificationServiceProvider).saveSettings(next);
    state = AsyncData(next);
    await ref.read(remindersControllerProvider.notifier).refreshSchedule();
  }
}

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettingsController, ReminderSettings>(
      ReminderSettingsController.new,
    );

/// The days each non-pill reminder was marked done. Pills have their own log
/// on the birth control screen.
class ReminderHistoryController
    extends AsyncNotifier<Map<String, List<DateTime>>> {
  static const storageKey = 'cc.reminders.done.v1';
  static const _keep = 60;

  @override
  Future<Map<String, List<DateTime>>> build() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final json =
          jsonDecode(prefs.getString(storageKey) ?? '{}')
              as Map<String, dynamic>;
      return json.map(
        (id, days) => MapEntry(id, [
          for (final day in days as List<dynamic>) DateTime.parse('$day'),
        ]),
      );
    } catch (_) {
      return const {};
    }
  }

  Future<void> record(String id, DateTime day) async {
    final current = await future;
    final days = {...?current[id], calendarDay(day)}.toList()
      ..sort((a, b) => b.compareTo(a));
    final next = {...current, id: days.take(_keep).toList()};
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      storageKey,
      jsonEncode({
        for (final entry in next.entries)
          entry.key: [for (final d in entry.value) d.toIso8601String()],
      }),
    )) {
      throw StateError('Could not save that. Please try again.');
    }
    state = AsyncData(next);
  }
}

final reminderHistoryProvider =
    AsyncNotifierProvider<
      ReminderHistoryController,
      Map<String, List<DateTime>>
    >(ReminderHistoryController.new);
