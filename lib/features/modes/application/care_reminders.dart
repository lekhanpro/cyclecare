import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/notification_service.dart';
import '../../reminders/application/reminders_controller.dart'
    show notificationServiceProvider;

/// One-off reminders for appointments and contraception dates.
///
/// Small on purpose: the features here only need "tell me at this time" and
/// "never mind", so they do not depend on how notifications are delivered.
abstract interface class CareReminders {
  /// False when notifications are not allowed or [when] has passed.
  Future<bool> schedule(
    String id, {
    required DateTime when,
    required String title,
    required String body,
  });

  Future<void> cancel(String id);
}

final careRemindersProvider = Provider<CareReminders>(
  (ref) => NotificationCareReminders(ref.watch(notificationServiceProvider)),
);

class NotificationCareReminders implements CareReminders {
  const NotificationCareReminders(this._service);

  final NotificationService _service;

  @override
  Future<bool> schedule(
    String id, {
    required DateTime when,
    required String title,
    required String body,
  }) async {
    if (!when.isAfter(DateTime.now())) return false;
    var environment = await _service.environment();
    if (environment.canRequest)
      environment = await _service.requestPermission();
    if (environment.blocked || environment.canRequest) return false;
    await _service.scheduleOneTimeNotification(
      id: NotificationService.notificationId(id),
      title: title,
      body: body,
      scheduledDate: when,
    );
    return true;
  }

  @override
  Future<void> cancel(String id) => _service.cancelReminder(id);
}
