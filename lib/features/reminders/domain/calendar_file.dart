import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show immutable;

import 'reminder_planner.dart' show NoticeRepeat;

// ─────────────────────────────────────────────────────────────────────────────
// Reminders as a calendar file
//
// A web app cannot be woken, but the calendar of the phone rings on its own.
// This writes the plan as iCalendar (RFC 5545), on the phone, with an alarm for
// each entry.
//
// Made again, it changes what is there instead of adding to it: an entry keeps
// its UID for good, and SEQUENCE goes up each time. What is no longer planned
// is sent once more as cancelled.
//
// A calendar is often copied to iCloud or Google, so nothing in the file says
// what it is about unless the person chose full text: not the title, not the
// UID, not the name of the program that wrote it.
// ─────────────────────────────────────────────────────────────────────────────

/// One entry, in the words it may show.
@immutable
class CalendarEntry {
  const CalendarEntry({
    required this.key,
    required this.when,
    required this.title,
    this.note,
    this.repeat = NoticeRepeat.never,
  });

  /// What it is on this phone. Never leaves it: see [CalendarExport.uidOf].
  final String key;
  final DateTime when;
  final String title;
  final String? note;
  final NoticeRepeat repeat;

  String get _print => '$when|$title|$note|${repeat.name}';
}

/// What was put into the calendar last time.
@immutable
class CalendarExport {
  const CalendarExport({
    required this.salt,
    this.sequence = 0,
    this.madeAt,
    this.starts = const {},
    this.print = '',
  });

  /// Random, made once. Turns keys into UIDs nobody can read back.
  final String salt;
  final int sequence;
  final DateTime? madeAt;

  /// UID to the start of the entry, and whether it repeats.
  final Map<String, (DateTime, bool)> starts;

  /// Stands for the plan that was exported.
  final String print;

  String uidOf(String key) =>
      '${sha256.convert(utf8.encode('$salt/$key')).toString().substring(0, 32)}'
      '@reminder.invalid';

  static String printOf(List<CalendarEntry> entries) => sha256
      .convert(
        utf8.encode((entries.map((e) => '${e.key}|${e._print}').toList()..sort())
            .join('\n')),
      )
      .toString()
      .substring(0, 16);

  /// Whether the calendar still says what the app would.
  bool matches(List<CalendarEntry> entries) =>
      madeAt != null && print == printOf(entries);

  Map<String, Object?> toJson() => {
    'salt': salt,
    'sequence': sequence,
    'madeAt': madeAt?.toIso8601String(),
    'print': print,
    'starts': {
      for (final MapEntry(key: uid, value: (at, repeats)) in starts.entries)
        uid: [at.toIso8601String(), repeats],
    },
  };

  static CalendarExport? fromJson(Object? json) {
    try {
      final map = json! as Map<String, dynamic>;
      return CalendarExport(
        salt: map['salt'] as String,
        sequence: map['sequence'] as int,
        madeAt: DateTime.tryParse(map['madeAt'] as String? ?? ''),
        print: map['print'] as String? ?? '',
        starts: {
          for (final entry in (map['starts'] as Map<String, dynamic>).entries)
            entry.key: (
              DateTime.parse((entry.value as List)[0] as String),
              (entry.value as List)[1] as bool,
            ),
        },
      );
    } catch (_) {
      return null;
    }
  }
}

/// The file for [entries], and what to remember for the next one.
(String, CalendarExport) writeCalendar(
  List<CalendarEntry> entries,
  CalendarExport before,
  DateTime now,
) {
  final sequence = before.madeAt == null ? 0 : before.sequence + 1;
  final starts = <String, (DateTime, bool)>{};
  final stamp = _utc(now);
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Reminders//Reminders 1.0//EN',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
  ];

  void event(
    String uid,
    DateTime when,
    String title, {
    String? note,
    NoticeRepeat repeat = NoticeRepeat.never,
    bool cancelled = false,
  }) {
    lines.addAll([
      'BEGIN:VEVENT',
      'UID:$uid',
      'DTSTAMP:$stamp',
      'SEQUENCE:$sequence',
      // No time zone: nine in the morning stays nine, wherever the phone is.
      // The app's own reminders do the same.
      'DTSTART:${_local(when)}',
      'DURATION:PT5M',
      if (_rule(repeat, when) case final rule?) 'RRULE:$rule',
      'SUMMARY:${_text(title)}',
      if (note != null && note.isNotEmpty) 'DESCRIPTION:${_text(note)}',
      'CLASS:PRIVATE',
      'TRANSP:TRANSPARENT',
      'STATUS:${cancelled ? 'CANCELLED' : 'CONFIRMED'}',
      if (!cancelled) ...[
        'BEGIN:VALARM',
        'ACTION:DISPLAY',
        'TRIGGER:PT0S',
        'DESCRIPTION:${_text(title)}',
        'END:VALARM',
      ],
      'END:VEVENT',
    ]);
  }

  for (final entry in entries) {
    final uid = before.uidOf(entry.key);
    starts[uid] = (entry.when, entry.repeat != NoticeRepeat.never);
    event(
      uid,
      entry.when,
      entry.title,
      note: entry.note,
      repeat: entry.repeat,
    );
  }
  for (final MapEntry(key: uid, value: (at, repeats))
      in before.starts.entries) {
    // One that has been and gone may stay where it is.
    if (starts.containsKey(uid) || (!repeats && at.isBefore(now))) continue;
    event(uid, at, 'Reminder', cancelled: true);
  }
  lines.add('END:VCALENDAR');

  return (
    lines.expand(_fold).map((line) => '$line\r\n').join(),
    CalendarExport(
      salt: before.salt,
      sequence: sequence,
      madeAt: now,
      starts: starts,
      print: CalendarExport.printOf(entries),
    ),
  );
}

String? _rule(NoticeRepeat repeat, DateTime when) => switch (repeat) {
  NoticeRepeat.never => null,
  NoticeRepeat.daily => 'FREQ=DAILY',
  NoticeRepeat.weekly =>
    'FREQ=WEEKLY;BYDAY=${const ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'][when.weekday - 1]}',
  NoticeRepeat.monthly => 'FREQ=MONTHLY;BYMONTHDAY=${when.day}',
};

String _two(int n) => '$n'.padLeft(2, '0');

String _local(DateTime t) =>
    '${'${t.year}'.padLeft(4, '0')}${_two(t.month)}${_two(t.day)}'
    'T${_two(t.hour)}${_two(t.minute)}${_two(t.second)}';

String _utc(DateTime t) => '${_local(t.toUtc())}Z';

String _text(String value) => value
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll(RegExp(r'\r\n|\r|\n'), r'\n')
    // Control characters are not allowed in a value.
    .replaceAll(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]'), '');

/// At most 75 bytes in a line, counted in UTF-8 and never inside a character.
Iterable<String> _fold(String line) sync* {
  var part = StringBuffer();
  var bytes = 0;
  for (final rune in line.runes) {
    final character = String.fromCharCode(rune);
    final length = utf8.encode(character).length;
    if (bytes + length > 75) {
      yield part.toString();
      part = StringBuffer(' ');
      bytes = 1;
    }
    part.write(character);
    bytes += length;
  }
  yield part.toString();
}
