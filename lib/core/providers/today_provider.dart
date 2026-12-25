import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/calendar_day.dart';

/// The clock, so tests can fix the date.
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Today, at local midnight. Changes at midnight and when the app comes back
/// to the foreground, so nothing keeps showing yesterday. Anything that
/// depends on the current day watches this instead of calling DateTime.now().
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<DateTime> with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  DateTime build() {
    final binding = _binding;
    binding?.addObserver(this);
    ref.onDispose(() {
      binding?.removeObserver(this);
      _midnight?.cancel();
    });
    final now = ref.watch(clockProvider)();
    _schedule(now);
    return calendarDay(now);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  /// Re-reads the clock. Listeners only hear about it when the day changed.
  void refresh() {
    final now = ref.read(clockProvider)();
    _schedule(now);
    final day = calendarDay(now);
    if (day != state) state = day;
  }

  void _schedule(DateTime now) {
    _midnight?.cancel();
    // Widget tests fail on pending timers, and never run across midnight.
    final binding = _binding;
    if (binding == null || '${binding.runtimeType}'.contains('Test')) return;
    final next = addCalendarDays(now, 1).add(const Duration(seconds: 1));
    _midnight = Timer(next.difference(now), refresh);
  }

  /// Null in plain unit tests, which have no widget binding.
  static WidgetsBinding? get _binding {
    try {
      return WidgetsBinding.instance;
    } catch (_) {
      return null;
    }
  }
}
