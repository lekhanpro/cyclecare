import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/web_frame.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/services/in_app_notices.dart';
import '../../../core/services/notification_access.dart';
import '../../../core/services/notification_service.dart';
import '../domain/calendar_file.dart';
import 'reminders_controller.dart';

final inAppNoticesProvider = Provider<InAppNotices>(
  (_) => InAppNotices.instance,
);

/// Hands the file to the phone. Tests replace it.
final openCalendarFileProvider = Provider<Future<bool> Function(String text)>(
  (_) =>
      (text) => openWebFile('reminders.ics', 'text/calendar', text),
);

/// The entries for the calendar: exactly what the app itself would show, in
/// the words the privacy setting allows.
List<CalendarEntry> calendarEntries(List<ScheduleRequest> waiting) => [
  for (final request in waiting)
    if (!(request.payload?.snoozed ?? false))
      CalendarEntry(
        key: '${request.id}',
        when: request.when,
        // The name of the app says what it is about.
        title: request.title == discreetTitle ? 'Reminder' : request.title,
        note: request.body == discreetBody ? null : request.body,
        repeat: request.repeat,
      ),
];

class CalendarState {
  const CalendarState({required this.last, required this.entries});

  final CalendarExport last;
  final List<CalendarEntry> entries;

  bool get made => last.madeAt != null;

  /// Something changed since the file was made.
  bool get outdated => made && !last.matches(entries);
}

class CalendarController extends AsyncNotifier<CalendarState> {
  static const storageKey = 'cc.reminders.calendar.v1';

  @override
  Future<CalendarState> build() async {
    final notices = ref.watch(inAppNoticesProvider);
    void changed() => ref.invalidateSelf();
    notices.changes.addListener(changed);
    ref.onDispose(() => notices.changes.removeListener(changed));
    // The plan stands once the reminders were read.
    await ref.watch(remindersControllerProvider.future);
    final prefs = await SharedPreferences.getInstance();
    CalendarExport? last;
    try {
      last = CalendarExport.fromJson(
        jsonDecode(prefs.getString(storageKey) ?? 'null'),
      );
    } catch (_) {
      // Unreadable: the next file starts over with new UIDs.
    }
    return CalendarState(
      last: last ?? CalendarExport(salt: _salt()),
      entries: calendarEntries(notices.waiting),
    );
  }

  static String _salt() {
    final random = Random.secure();
    return base64UrlEncode([for (var i = 0; i < 16; i++) random.nextInt(256)]);
  }

  /// Makes the file and hands it over. False when the person closed the sheet.
  Future<bool> put() async {
    final now = await future;
    final (text, next) = writeCalendar(
      now.entries,
      now.last,
      ref.read(clockProvider)(),
    );
    // Saved first: a file that reached the calendar without being remembered
    // would double everything next time. The other way round costs a number.
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(storageKey, jsonEncode(next.toJson()))) {
      throw StateError('Could not save. Please try again.');
    }
    final handed = await ref.read(openCalendarFileProvider)(text);
    if (!handed) {
      await prefs.setString(storageKey, jsonEncode(now.last.toJson()));
    }
    ref.invalidateSelf();
    return handed;
  }
}

final calendarControllerProvider =
    AsyncNotifierProvider<CalendarController, CalendarState>(
      CalendarController.new,
    );
