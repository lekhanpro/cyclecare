import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/utils/calendar_day.dart';
import '../data/partner_storage.dart';
import '../domain/partner_share_code.dart';
import 'partner_erase.dart';
import 'partner_providers.dart';

/// The partner's own reminder before an estimated period. Off until chosen.
class PartnerReminderSettings {
  const PartnerReminderSettings({
    this.enabled = false,
    this.daysBefore = 2,
    this.hour = 9,
    this.minute = 0,
  });
  final bool enabled;
  final int daysBefore;
  final int hour;
  final int minute;

  PartnerReminderSettings copyWith({
    bool? enabled,
    int? daysBefore,
    int? hour,
    int? minute,
  }) => PartnerReminderSettings(
    enabled: enabled ?? this.enabled,
    daysBefore: daysBefore ?? this.daysBefore,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
  );

  String encode() => jsonEncode({
    'on': enabled,
    'days': daysBefore,
    'hour': hour,
    'minute': minute,
  });

  static PartnerReminderSettings decode(String? raw) {
    if (raw == null) return const PartnerReminderSettings();
    try {
      final j = jsonDecode(raw) as Map;
      return PartnerReminderSettings(
        enabled: j['on'] == true,
        daysBefore: (j['days'] as int).clamp(0, 7),
        hour: (j['hour'] as int).clamp(0, 23),
        minute: (j['minute'] as int).clamp(0, 59),
      );
    } catch (_) {
      return const PartnerReminderSettings();
    }
  }
}

/// Schedules reminders on this phone from the dates that were shared.
///
/// No server or push service is involved. The text says nothing about a cycle
/// or a person, because a lock screen can be read by anybody.
class PartnerReminders {
  PartnerReminders({NotificationService? notifications})
    : _notifications = notifications ?? NotificationService();
  final NotificationService _notifications;

  static const title = 'CycleCare';
  static const body = 'You asked for a reminder today.';

  /// Versions before 3.2 scheduled up to three at once. All are cancelled.
  static const _slots = 3;

  /// A reminder rings only while the update it came from is younger than this.
  /// It is set on this phone and cannot hear that the dates no longer hold, for
  /// example after a loss.
  static const freshDays = 14;
  static String _id(int slot) => 'partner_$slot';

  /// The next moment to remind for [snapshot], one at most. The one after it is
  /// planned when a newer update arrives.
  static List<DateTime> plan(
    PartnerSnapshot? snapshot,
    PartnerReminderSettings settings,
    DateTime now,
  ) {
    if (snapshot == null || !settings.enabled || snapshot.isExpiredAt(now)) {
      return const [];
    }
    final starts = [
      ?(snapshot.nextPeriodEarliest ?? snapshot.nextPeriod),
      for (final f in snapshot.forecasts ?? const <SharedPeriod>[]) f.start,
    ];
    return [
          for (final start in starts)
            if (addCalendarDays(start, -settings.daysBefore) case final day)
              DateTime(
                day.year,
                day.month,
                day.day,
                settings.hour,
                settings.minute,
              ),
        ]
        .where((t) => t.isAfter(now))
        .take(1)
        .where((t) => calendarDaysBetween(snapshot.day, t) < freshDays)
        .toList();
  }

  Future<void> cancel() async {
    try {
      for (var i = 0; i < _slots; i++) {
        await _notifications.cancelReminder(_id(i));
      }
    } catch (_) {
      // No notification service on this platform, so nothing is scheduled.
    }
  }

  /// Replaces what is scheduled. False when the system refused.
  Future<bool> apply(List<DateTime> times) async {
    await cancel();
    try {
      for (final (i, time) in times.indexed) {
        await _notifications.scheduleOneTimeNotification(
          id: NotificationService.notificationId(_id(i)),
          title: title,
          body: body,
          scheduledDate: time,
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Asks the system for permission. False when it is refused.
  Future<bool> allow() async {
    try {
      final now = await _notifications.environment();
      if (!now.canRequest) return !now.blocked;
      return !(await _notifications.requestPermission()).blocked;
    } catch (_) {
      return false;
    }
  }
}

final partnerRemindersProvider = Provider<PartnerReminders>(
  (_) => PartnerReminders(),
);

class PartnerReminderController extends AsyncNotifier<PartnerReminderSettings> {
  PartnerStorage get _storage => ref.read(partnerStorageProvider);

  @override
  Future<PartnerReminderSettings> build() async {
    rebuildAfterErase(ref);
    await partnerEraseSettled();
    return PartnerReminderSettings.decode(
      await _storage.read(PartnerKeys.reminder),
    );
  }

  Future<void> save(PartnerReminderSettings next) async {
    await _storage.write(PartnerKeys.reminder, next.encode());
    state = AsyncData(next);
  }
}

final partnerReminderProvider =
    AsyncNotifierProvider<PartnerReminderController, PartnerReminderSettings>(
      PartnerReminderController.new,
    );
