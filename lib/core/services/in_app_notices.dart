import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../features/reminders/domain/reminder_planner.dart' show NoticeRepeat;
import '../utils/calendar_day.dart';
import 'notification_access.dart';
import 'notification_actions.dart' show snoozeFor, snoozeIdFor;

/// Reminders of the web version, which nothing can wake once it is closed.
///
/// It takes the same plan a phone would, keeps it in memory while the app is
/// open, and hands over what is due through [due] for the app to show itself.
/// The rest of the plan, [waiting], is what goes into a calendar file.
class InAppNotices implements NotificationGateway {
  InAppNotices({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// Every `NotificationService` of the web version uses this one.
  static final InAppNotices instance = InAppNotices();

  final DateTime Function() _clock;
  final Map<int, ScheduleRequest> _waiting = {};
  final ValueNotifier<List<ScheduleRequest>> _due = ValueNotifier(const []);
  final ValueNotifier<int> _changes = ValueNotifier(0);
  Timer? _timer;

  /// What came due while the app was open and was not answered yet.
  ValueListenable<List<ScheduleRequest>> get due => _due;

  /// Counts up whenever [waiting] may have changed.
  ValueListenable<int> get changes => _changes;

  /// What is still ahead, soonest first.
  List<ScheduleRequest> get waiting =>
      _waiting.values.toList()..sort((a, b) => a.when.compareTo(b.when));

  @override
  Future<void> initialize() async {}

  @override
  Future<bool?> notificationsEnabled() async => true;

  @override
  Future<bool?> requestNotificationPermission() async => true;

  @override
  Future<bool?> exactAlarmsAllowed() async => null;

  @override
  Future<bool?> requestExactAlarms() async => null;

  @override
  bool get canOpenSystemSettings => false;

  @override
  Future<bool> openSystemSettings() async => false;

  @override
  Future<void> schedule(ScheduleRequest request, {required bool exact}) async {
    // A tab in the background stands still, so what is due may not have been
    // seen yet when the plan is made again. It must not vanish with it.
    _collect();
    _waiting[request.id] = request;
    _changed();
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
  }) async => _add(
    ScheduleRequest(
      id: id,
      title: title,
      body: body,
      when: _clock(),
      channelId: channelId,
      channelName: channelName,
      channelDescription: '',
    ),
  );

  @override
  Future<void> cancel(int id) async {
    _collect();
    _waiting.remove(id);
    _changed();
  }

  @override
  Future<void> cancelAll() async {
    _waiting.clear();
    _due.value = const [];
    _changed();
  }

  /// Answered or put away.
  void dismiss(int id) => _due.value = [
    for (final notice in _due.value)
      if (notice.id != id) notice,
  ];

  /// Shows it again in a while.
  void snooze(ScheduleRequest request) {
    dismiss(request.id);
    final id = snoozeIdFor(request.id);
    _waiting[id] = ScheduleRequest(
      id: id,
      title: request.title,
      body: request.body,
      when: _clock().add(snoozeFor),
      channelId: request.channelId,
      channelName: request.channelName,
      channelDescription: request.channelDescription,
      privacy: request.privacy,
      payload: request.payload,
      doneLabel: request.doneLabel,
    );
    _changed();
  }

  void _add(ScheduleRequest request) => _due.value = [
    for (final notice in _due.value)
      if (notice.id != request.id) notice,
    request,
  ];

  /// Moves what is due from [_waiting] to [_due].
  void _collect() {
    final now = _clock();
    for (final request in waiting) {
      if (request.when.isAfter(now)) break;
      _waiting.remove(request.id);
      _add(request);
      final next = nextOf(request.when, request.repeat, now);
      if (next != null) _waiting[request.id] = _at(request, next);
    }
  }

  void _changed() {
    _changes.value++;
    _timer?.cancel();
    if (_waiting.isEmpty) return;
    final wait = waiting.first.when.difference(_clock());
    // Asked again every half hour: a timer that runs while a phone sleeps, or
    // over a change of the clock, is not to be trusted for longer.
    _timer = Timer(
      wait < Duration.zero
          ? Duration.zero
          : wait > const Duration(minutes: 30)
          ? const Duration(minutes: 30)
          : wait,
      () {
        _collect();
        _changed();
      },
    );
  }

  /// The first time after [now] a repeating notice comes again.
  @visibleForTesting
  static DateTime? nextOf(DateTime first, NoticeRepeat repeat, DateTime now) {
    if (repeat == NoticeRepeat.never) return null;
    var next = first;
    while (!next.isAfter(now)) {
      final day = switch (repeat) {
        NoticeRepeat.daily => addCalendarDays(calendarDay(next), 1),
        NoticeRepeat.weekly => addCalendarDays(calendarDay(next), 7),
        _ => DateTime(next.year, next.month + 1, next.day),
      };
      next = DateTime(day.year, day.month, day.day, first.hour, first.minute);
    }
    return next;
  }

  static ScheduleRequest _at(ScheduleRequest request, DateTime when) =>
      ScheduleRequest(
        id: request.id,
        title: request.title,
        body: request.body,
        when: when,
        channelId: request.channelId,
        channelName: request.channelName,
        channelDescription: request.channelDescription,
        repeat: request.repeat,
        privacy: request.privacy,
        payload: request.payload,
        doneLabel: request.doneLabel,
      );
}
