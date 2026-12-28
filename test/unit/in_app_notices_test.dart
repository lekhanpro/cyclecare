import 'package:cyclecare/core/services/in_app_notices.dart';
import 'package:cyclecare/core/services/notification_access.dart';
import 'package:cyclecare/features/reminders/application/calendar_controller.dart';
import 'package:cyclecare/features/reminders/domain/reminder_planner.dart'
    show NoticeRepeat;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

ScheduleRequest _request(
  int id,
  DateTime when, {
  NoticeRepeat repeat = NoticeRepeat.never,
  String title = 'CycleCare',
  String body = 'You have a reminder.',
}) => ScheduleRequest(
  id: id,
  title: title,
  body: body,
  when: when,
  channelId: 'c',
  channelName: 'C',
  channelDescription: '',
  repeat: repeat,
);

void main() {
  final start = DateTime(2026, 12, 28, 20, 59);

  test('shows what is due while open and keeps the next one', () {
    fakeAsync((async) {
      final notices = InAppNotices(clock: () => start.add(async.elapsed));
      notices.schedule(
        _request(
          1,
          DateTime(2026, 12, 28, 21),
          repeat: NoticeRepeat.daily,
        ),
        exact: true,
      );
      expect(notices.due.value, isEmpty);
      async.elapse(const Duration(minutes: 2));
      expect(notices.due.value.single.id, 1);
      expect(notices.waiting.single.when, DateTime(2026, 12, 29, 21));

      notices.snooze(notices.due.value.single);
      expect(notices.due.value, isEmpty);
      async.elapse(const Duration(minutes: 16));
      expect(notices.due.value, hasLength(1));
      notices.cancelAll();
    });
  });

  test('a plan made again after a sleep does not swallow what was due', () {
    var now = start;
    final notices = InAppNotices(clock: () => now);
    notices.schedule(_request(1, DateTime(2026, 12, 28, 21)), exact: true);
    now = DateTime(2026, 12, 28, 22);
    notices.schedule(_request(1, DateTime(2026, 12, 29, 21)), exact: true);
    expect(notices.due.value.single.when, DateTime(2026, 12, 28, 21));
    expect(notices.waiting.single.when, DateTime(2026, 12, 29, 21));
    notices.cancelAll();
  });

  test('repeats keep the hour over months of different length', () {
    final next = InAppNotices.nextOf(
      DateTime(2027, 1, 28, 10),
      NoticeRepeat.monthly,
      DateTime(2027, 2, 28, 10),
    );
    expect(next, DateTime(2027, 3, 28, 10));
  });

  test('the calendar never carries the name of the app', () {
    final entries = calendarEntries([
      _request(1, start),
      _request(2, start, title: 'Pill time', body: 'Time to take your pill.'),
    ]);
    expect((entries[0].title, entries[0].note), ('Reminder', null));
    expect(entries[1].note, 'Time to take your pill.');
  });
}
