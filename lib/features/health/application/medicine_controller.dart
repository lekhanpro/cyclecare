import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../pregnancy/data/json_record_store.dart';
import '../../reminders/application/reminders_controller.dart';
import '../../reminders/domain/reminder.dart';
import '../domain/medicine.dart';

export '../domain/medicine.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Medicines, kept on the phone only
//
// The list, and a record of each day something was taken. A tick on Today, a
// tick on the medicines page and "Taken" on a reminder all write the same
// record, and the doctor's report, the spreadsheet and the backup read it.
// ─────────────────────────────────────────────────────────────────────────────

/// The medicines somebody added, in their own order.
final medicinesProvider =
    AsyncNotifierProvider<MedicinesNotifier, List<Medicine>>(
      MedicinesNotifier.new,
    );

class MedicinesNotifier extends AsyncNotifier<List<Medicine>> {
  static const storageKey = 'cc.health.medicines.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  Future<List<Medicine>> build() async =>
      readRows((await _store.read()).data['medicines'], Medicine.fromJson);

  /// Adds [medicine], or replaces the one with its id in place.
  ///
  /// A new medicine named like a medicine reminder that has none takes that
  /// reminder over, with its id, so the days already ticked for it stay its
  /// own: the same as editing the reminder's own entry.
  Future<void> save(Medicine medicine) async {
    final now = await future;
    final known = now.any((m) => m.id == medicine.id);
    final added = known ? medicine : await _takeOver(medicine, now);
    await _write([
      for (final m in now) m.id == medicine.id ? medicine : m,
      if (!known) added,
    ]);
  }

  Future<Medicine> _takeOver(Medicine medicine, List<Medicine> now) async {
    if (medicine.reminderId != null) return medicine;
    final List<Reminder> reminders;
    try {
      reminders = await ref.read(remindersControllerProvider.future);
    } catch (_) {
      return medicine;
    }
    for (final reminder in reminders) {
      if (reminder.type != ReminderType.medicationReminder) continue;
      if (_belongingTo(reminder, now) != null) continue;
      if (_belongingTo(reminder, [medicine]) == null) continue;
      final own = medicineOfReminder(reminder);
      if (now.any((m) => m.id == own.id)) continue;
      return Medicine(
        id: own.id,
        name: medicine.name,
        dose: medicine.dose,
        days: medicine.days,
        reminderId: reminder.id,
      );
    }
    return medicine;
  }

  /// The days it was taken stay in the record.
  Future<void> remove(String id) async => _write([
    for (final m in await future)
      if (m.id != id) m,
  ]);

  Future<void> _write(List<Medicine> next) async {
    await _store.write({
      'medicines': [for (final m in next) m.toJson()],
    });
    state = AsyncData(next);
  }
}

/// What was taken, by day.
final medicineDaysProvider =
    AsyncNotifierProvider<MedicineDaysNotifier, MedicineDays>(
      MedicineDaysNotifier.new,
    );

class MedicineDaysNotifier extends AsyncNotifier<MedicineDays> {
  static const storageKey = 'cc.health.medicine_days.v1';

  Future<void> _pending = Future.value();

  @override
  Future<MedicineDays> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return _fromReminders();
    try {
      return MedicineDays.fromJson(jsonDecode(raw));
    } catch (_) {
      return const MedicineDays();
    }
  }

  /// Before there was this record, "Taken" on a medicine reminder was only
  /// kept with the reminder. Those days are brought over once.
  Future<MedicineDays> _fromReminders() async {
    final history = await ref.read(reminderHistoryProvider.future);
    if (history.isEmpty) return const MedicineDays();
    var days = const MedicineDays();
    for (final reminder
        in await ref.read(notificationServiceProvider).loadReminders()) {
      if (reminder.type != ReminderType.medicationReminder) continue;
      for (final day in history[reminder.id] ?? const <DateTime>[]) {
        days = days.mark(medicineOfReminder(reminder), day, taken: true);
      }
    }
    if (days.byDay.isNotEmpty) await _save(days);
    return days;
  }

  Future<void> _save(MedicineDays days) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(storageKey, jsonEncode(days.toJson()))) {
      throw StateError('Could not save that. Please try again.');
    }
  }

  /// One at a time, so two quick ticks never overwrite each other.
  Future<void> setTaken(Medicine medicine, DateTime day, bool taken) {
    final task = _pending.then((_) async {
      final next = (await future).mark(medicine, day, taken: taken);
      await _save(next);
      state = AsyncData(next);
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  /// "Taken" on the notification of [reminder] counts like a tick in the app.
  Future<void> takenFromReminder(Reminder reminder, DateTime day) async {
    final medicines = await ref.read(medicinesProvider.future);
    await setTaken(
      _belongingTo(reminder, medicines) ?? medicineOfReminder(reminder),
      day,
      true,
    );
  }
}

/// A medicine reminder made on its own, seen as a medicine. It becomes a real
/// one, with the same id and record, the first time it is edited.
Medicine medicineOfReminder(Reminder reminder) => Medicine(
  id: 'reminder:${reminder.id}',
  name: reminder.title,
  days: reminder.everyDays == 7
      ? {(reminder.startDate ?? reminder.createdAt ?? DateTime.now()).weekday}
      : reminder.weekdays?.toSet() ?? Medicine.everyDay,
  reminderId: reminder.id,
);

Medicine? _belongingTo(Reminder reminder, List<Medicine> medicines) {
  String plain(String name) => name.trim().toLowerCase();
  return medicines.where((m) => m.reminderId == reminder.id).firstOrNull ??
      medicines
          .where(
            (m) =>
                m.reminderId == null && plain(m.name) == plain(reminder.title),
          )
          .firstOrNull;
}

/// A medicine and the reminder that goes with it.
typedef MedicineEntry = ({Medicine medicine, Reminder? reminder});

/// Every medicine: those added here, and any medicine reminder that is on.
final medicineEntriesProvider = Provider<List<MedicineEntry>>((ref) {
  final medicines =
      ref.watch(medicinesProvider).valueOrNull ?? const <Medicine>[];
  final reminders = [
    for (final r
        in ref.watch(remindersControllerProvider).valueOrNull ??
            const <Reminder>[])
      if (r.type == ReminderType.medicationReminder) r,
  ];
  final owners = {
    for (final r in reminders) r.id: _belongingTo(r, medicines)?.id,
  };
  return [
    for (final m in medicines)
      (
        medicine: m,
        reminder: reminders.where((r) => owners[r.id] == m.id).firstOrNull,
      ),
    for (final r in reminders)
      if (owners[r.id] == null && r.enabled)
        (medicine: medicineOfReminder(r), reminder: r),
  ];
});
