// Review 3.1, finding 18: adding a medicine with the name of a medicine
// reminder takes the reminder over with its record, instead of hiding the
// days already ticked for it.

import 'package:cyclecare/core/services/notification_actions.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/health/application/medicine_controller.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/reminders/domain/reminder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 12, 21);

  const reminder = Reminder(
    id: 'custom_1',
    type: ReminderType.medicationReminder,
    title: 'Iron',
    body: 'It’s time.',
    hour: 9,
    minute: 0,
  );

  late NotificationService service;

  Future<ProviderContainer> open() async {
    SharedPreferences.setMockInitialValues(const {});
    service = NotificationService(gateway: FakeNotificationGateway());
    final container = ProviderContainer(
      overrides: [notificationServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);
    await service.saveReminders([reminder]);
    await container.read(remindersControllerProvider.future);
    await container
        .read(remindersControllerProvider.notifier)
        .markDone(ReminderDone('custom_1', day.add(const Duration(hours: 9))));
    expect(
      container.read(medicineDaysProvider).requireValue.all.single.medicineId,
      'reminder:custom_1',
    );
    return container;
  }

  test('a new medicine of the same name keeps the reminder\'s ticks', () async {
    final container = await open();
    await container
        .read(medicinesProvider.notifier)
        .save(const Medicine(id: 'med_new', name: ' iron ', dose: '14 mg'));

    final entries = container.read(medicineEntriesProvider);
    expect(entries, hasLength(1));
    final medicine = entries.single.medicine;
    expect(medicine.id, 'reminder:custom_1');
    expect(medicine.reminderId, 'custom_1');
    expect(medicine.dose, '14 mg');
    expect(entries.single.reminder?.id, 'custom_1');
    final days = container.read(medicineDaysProvider).requireValue;
    expect(days.isTaken(medicine.id, day), isTrue);

    // Ticking the same day again is one record, and unticking clears it.
    await container
        .read(medicineDaysProvider.notifier)
        .setTaken(medicine, day, true);
    expect(
      container.read(medicineDaysProvider).requireValue.all,
      hasLength(1),
    );
    await container
        .read(medicineDaysProvider.notifier)
        .setTaken(medicine, day, false);
    expect(container.read(medicineDaysProvider).requireValue.all, isEmpty);
  });

  test('a reminder that already has its medicine is not taken over', () async {
    final container = await open();
    final medicines = container.read(medicinesProvider.notifier);
    await medicines.save(
      const Medicine(id: 'first', name: 'Iron', reminderId: 'custom_1'),
    );
    await medicines.save(const Medicine(id: 'second', name: 'Iron'));
    final ids = [
      for (final e in container.read(medicineEntriesProvider)) e.medicine.id,
    ];
    expect(ids, ['first', 'second']);
  });

  test('a medicine with another name is left as it is', () async {
    final container = await open();
    await container
        .read(medicinesProvider.notifier)
        .save(const Medicine(id: 'vit', name: 'Vitamin D'));
    final ids = [
      for (final e in container.read(medicineEntriesProvider)) e.medicine.id,
    ];
    expect(ids, containsAll(['vit', 'reminder:custom_1']));
  });
}
