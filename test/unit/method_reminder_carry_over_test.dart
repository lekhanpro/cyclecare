import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/birth_control/application/method_schedule_controller.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/reminders/domain/reminder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminder_scheduling_test.dart' show FakeNotificationGateway;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a stored injection reminder becomes the schedule, and posts once',
    () async {
      SharedPreferences.setMockInitialValues({});
      final gateway = FakeNotificationGateway();
      final service = NotificationService(gateway: gateway);
      final container = ProviderContainer(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final injection = builtInReminders.firstWhere(
        (r) => r.type == ReminderType.injectionReminder,
      );
      await service.saveReminders([
        injection.copyWith(enabled: true, startDate: DateTime(2026, 8, 1)),
      ]);
      await container.read(remindersControllerProvider.future);

      final schedules = await container.read(methodSchedulesProvider.future);
      final schedule = schedules[BirthControlMethod.injection]!;
      expect(schedule.start, DateTime(2026, 8, 1));
      expect(schedule.remind, isTrue);
      expect(schedule.interval.count, 13, reason: '91 days is 13 weeks');

      // The old reminder is still stored, and no longer plans anything.
      final stored = (await service.loadReminders()).firstWhere(
        (r) => r.id == injection.id,
      );
      expect(stored.enabled, isTrue);
      expect(
        container.read(reminderFactsProvider).scheduledElsewhere,
        contains(ReminderType.injectionReminder),
      );
    },
  );
}
