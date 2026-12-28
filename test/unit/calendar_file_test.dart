import 'dart:convert';

import 'package:cyclecare/features/reminders/domain/calendar_file.dart';
import 'package:cyclecare/features/reminders/domain/reminder_planner.dart'
    show NoticeRepeat;
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 28, 10);
const _fresh = CalendarExport(salt: 'salt');

CalendarEntry _entry(
  String key, {
  DateTime? when,
  String title = 'Reminder',
  String? note,
  NoticeRepeat repeat = NoticeRepeat.never,
}) => CalendarEntry(
  key: key,
  when: when ?? DateTime(2026, 12, 29, 21),
  title: title,
  note: note,
  repeat: repeat,
);

List<String> _lines(String text) =>
    text.replaceAll('\r\n ', '').split('\r\n');

void main() {
  test('an entry has its time, its rule and an alarm', () {
    final (text, _) = writeCalendar(
      [_entry('1', repeat: NoticeRepeat.daily)],
      _fresh,
      _now,
    );
    expect(
      _lines(text),
      containsAllInOrder([
        'BEGIN:VCALENDAR',
        'VERSION:2.0',
        'BEGIN:VEVENT',
        'SEQUENCE:0',
        'DTSTART:20261229T210000',
        'RRULE:FREQ=DAILY',
        'SUMMARY:Reminder',
        'BEGIN:VALARM',
        'TRIGGER:PT0S',
        'END:VALARM',
        'END:VEVENT',
        'END:VCALENDAR',
      ]),
    );
    expect(text, endsWith('END:VCALENDAR\r\n'));
    expect(RegExp(r'(?<!\r)\n').hasMatch(text), isFalse);
  });

  test('weekly and monthly entries name their day', () {
    final (text, _) = writeCalendar(
      [
        _entry('1', repeat: NoticeRepeat.weekly),
        _entry(
          '2',
          when: DateTime(2027, 1, 28, 10),
          repeat: NoticeRepeat.monthly,
        ),
      ],
      _fresh,
      _now,
    );
    expect(text, contains('RRULE:FREQ=WEEKLY;BYDAY=TU'));
    expect(text, contains('RRULE:FREQ=MONTHLY;BYMONTHDAY=28'));
  });

  test('made again it keeps the UID, counts up and takes back the rest', () {
    final (one, after) = writeCalendar(
      [_entry('pill', repeat: NoticeRepeat.daily), _entry('water')],
      _fresh,
      _now,
    );
    final (two, later) = writeCalendar(
      [_entry('pill', when: DateTime(2026, 12, 29, 22))],
      after,
      _now.add(const Duration(hours: 1)),
    );
    List<String> uids(String text) =>
        _lines(text).where((l) => l.startsWith('UID:')).toList();
    expect(uids(two), uids(one));
    expect(two, contains('SEQUENCE:1'));
    expect('STATUS:CANCELLED'.allMatches(two), hasLength(1));
    expect('BEGIN:VALARM'.allMatches(two), hasLength(1));
    // Taken back once, not for ever.
    final (three, _) = writeCalendar(
      [_entry('pill')],
      later,
      _now.add(const Duration(hours: 2)),
    );
    expect(three, isNot(contains('CANCELLED')));
  });

  test('a single entry that has been is left alone', () {
    final (_, after) = writeCalendar([_entry('visit')], _fresh, _now);
    final (text, _) = writeCalendar(const [], after, DateTime(2027));
    expect(text, isNot(contains('VEVENT')));
  });

  test('the UID does not give the key away', () {
    final uid = _fresh.uidOf('pill_reminder_default');
    expect(uid, isNot(contains('pill')));
    expect(uid, isNot(const CalendarExport(salt: 'x').uidOf(
      'pill_reminder_default',
    )));
  });

  test('words of the person are escaped and folded within a letter', () {
    final title = 'Ärztin, 9:00; ${'ಮಾತ್ರೆ 💊 ' * 12}\nzwei\\drei';
    final (text, _) = writeCalendar(
      [_entry('1', title: title)],
      _fresh,
      _now,
    );
    for (final line in text.split('\r\n')) {
      expect(utf8.encode(line).length, lessThanOrEqualTo(75));
    }
    final summary = _lines(text).firstWhere((l) => l.startsWith('SUMMARY:'));
    expect(
      summary
          .substring(8)
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\,', ',')
          .replaceAll(r'\;', ';')
          .replaceAll(r'\\', r'\'),
      title,
    );
  });

  test('remembered through storage, and says when it is out of date', () {
    final entries = [_entry('1', repeat: NoticeRepeat.daily)];
    final (_, after) = writeCalendar(entries, _fresh, _now);
    final read = CalendarExport.fromJson(jsonDecode(jsonEncode(after)))!;
    expect(read.matches(entries), isTrue);
    expect(read.matches([_entry('1')]), isFalse);
    expect(read.starts, after.starts);
    expect(CalendarExport.fromJson('nonsense'), isNull);
  });
}
