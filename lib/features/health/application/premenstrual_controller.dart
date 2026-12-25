import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../domain/premenstrual_checkin.dart';

/// Daily ratings by day. Stored as `{ "2026-12-01": { "low": 2 } }`.
final checkInsProvider =
    AsyncNotifierProvider<CheckInsNotifier, Map<DateTime, CheckIn>>(
      CheckInsNotifier.new,
    );

class CheckInsNotifier extends AsyncNotifier<Map<DateTime, CheckIn>> {
  static const storageKey = 'cc.health.premenstrual.v1';

  static String _id(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

  @override
  Future<Map<DateTime, CheckIn>> build() async {
    final raw = (await SharedPreferences.getInstance()).getString(storageKey);
    if (raw == null) return const {};
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final MapEntry(:key, :value) in json.entries)
        if (CheckIn.tryParse(key, value) case final checkIn?)
          checkIn.date: checkIn,
    };
  }

  /// Saves the day's ratings. An empty map removes the day.
  Future<void> save(DateTime day, Map<CheckInItem, int> ratings) async {
    final date = calendarDay(day);
    final next = {...await future}..remove(date);
    if (ratings.isNotEmpty) next[date] = CheckIn(date, Map.of(ratings));
    final prefs = await SharedPreferences.getInstance();
    final json = {
      for (final checkIn in next.values) _id(checkIn.date): checkIn.toJson(),
    };
    if (!await prefs.setString(storageKey, jsonEncode(json))) {
      throw StateError('Could not save your check-in.');
    }
    state = AsyncData(next);
  }
}

final checkInReportProvider = Provider<CheckInReport>((ref) {
  final periods =
      ref.watch(cycleTrackerControllerProvider).valueOrNull?.periods ??
      const [];
  final checkIns = ref.watch(checkInsProvider).valueOrNull ?? const {};
  return compareCheckIns(checkIns.values.toList(), periods);
});
