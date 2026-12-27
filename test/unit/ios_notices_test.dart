import 'package:cyclecare/core/services/notification_actions.dart';
import 'package:cyclecare/features/reminders/domain/ios_notices.dart';
import 'package:cyclecare/features/reminders/domain/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10);
  PlannedNotice notice(DateTime when, NoticeRepeat repeat) =>
      PlannedNotice(when: when, title: 't', body: 'b', repeat: repeat);

  test('a repeating notice that starts with the next match stays', () {
    final tonight = notice(DateTime(2026, 11, 2, 21), NoticeRepeat.daily);
    final tomorrow = notice(DateTime(2026, 11, 3, 8), NoticeRepeat.daily);
    final friday = notice(DateTime(2026, 11, 6, 9), NoticeRepeat.weekly);
    expect(iosNotices([tonight, tomorrow, friday], now), [
      tonight,
      tomorrow,
      friday,
    ]);
  });

  test('a pill taken today is not asked for again tonight', () {
    final plan = iosNotices([
      notice(DateTime(2026, 11, 3, 21), NoticeRepeat.daily),
    ], now);
    expect(plan, hasLength(iosHorizonDays));
    expect(plan.first.when, DateTime(2026, 11, 3, 21));
    expect(plan[1].when, DateTime(2026, 11, 4, 21));
    expect(plan.every((n) => n.repeat == NoticeRepeat.never), isTrue);
  });

  test('never more than an iPhone keeps, the soonest first', () {
    final notices = [
      for (var day = 80; day > 0; day--)
        notice(now.add(Duration(days: day)), NoticeRepeat.never),
      notice(now.add(const Duration(days: 90)), NoticeRepeat.daily),
    ];
    final kept = iosFitting(
      notices,
      repeats: (n) => n.repeat != NoticeRepeat.never,
      when: (n) => n.when,
    );
    expect(kept, hasLength(iosMaxWaiting));
    expect(kept, contains(notices.last));
    expect(kept, contains(notices[79]));
    expect(kept, isNot(contains(notices.first)));
  });

  test('the buttons a dose needs are named in advance', () {
    final categories = notificationSettings('icon').iOS!.notificationCategories;
    for (final label in ['Taken', 'Done']) {
      final id = notificationDetails(
        channelId: 'c',
        channelName: 'c',
        doneLabel: label,
      ).iOS!.categoryIdentifier;
      final category = categories.singleWhere((c) => c.identifier == id);
      expect(category.actions.map((a) => a.identifier), [
        doneActionId,
        snoozeActionId,
      ]);
      expect(category.actions.first.title, label);
    }
  });
}
