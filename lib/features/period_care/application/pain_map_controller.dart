import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/presentation/calendar_day_sheet.dart' show DayPlace;
import '../domain/pain_map.dart';

export '../domain/body_places.dart';
export '../domain/pain_map.dart';

/// Where it hurt, one map a day, newest first. Kept on the phone only.
final painMapProvider =
    AsyncNotifierProvider<PainMapNotifier, List<PainMapDay>>(
      PainMapNotifier.new,
    );

class PainMapNotifier extends AsyncNotifier<List<PainMapDay>> {
  static const storageKey = 'cc.period_care.pain_map.v1';
  static const _store = JsonRecordStore(storageKey);

  Future<void> _pending = Future.value();

  /// Rows this version cannot read, written back as they were.
  List<Object?> _unreadable = const [];

  @override
  Future<List<PainMapDay>> build() async {
    final raw = (await _store.read()).data['maps'];
    final days = <PainMapDay>[];
    final unreadable = <Object?>[];
    for (final row in raw is List ? raw : const []) {
      final day = row is Map
          ? PainMapDay.fromJson(row.map((k, v) => MapEntry('$k', v)))
          : null;
      day == null ? unreadable.add(row) : days.add(day);
    }
    _unreadable = unreadable;
    return days..sort((a, b) => b.day.compareTo(a.day));
  }

  /// Changes the marks of [date]. A day without marks has no map: an empty one
  /// would read as "nothing hurt", which nobody said.
  Future<void> edit(
    DateTime date,
    Map<String, PainMark> Function(Map<String, PainMark> marks) change,
  ) {
    final task = _pending.then((_) async {
      final day = calendarDay(date);
      final now = await future;
      final old = now.where((d) => d.day == day).firstOrNull;
      final map = PainMapDay(
        day,
        change({...?old?.marks}),
        old?.unknown ?? const {},
      );
      final next = [
        for (final other in now)
          if (other.day != day) other,
        if (map.marks.isNotEmpty || map.unknown.isNotEmpty) map,
      ]..sort((a, b) => b.day.compareTo(a.day));
      // Shown at once: a finger is drawing.
      state = AsyncData(next);
      try {
        await _store.write({
          'maps': [for (final d in next) d.toJson(), ..._unreadable],
        });
      } catch (_) {
        state = AsyncData(now);
        rethrow;
      }
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }
}

/// The estimated phase of a past day, or null as a whole where the app may not
/// speak of phases: in pregnancy, after one, on hormones, or switched off.
final painPhaseProvider = Provider<CyclePhase? Function(DateTime day)?>((ref) {
  final policy = ref.watch(estimatePolicyProvider);
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (!policy.phases || tracker == null) return null;
  final ovulation =
      policy.fertility &&
      ref.watch(appSettingsSyncProvider.select((s) => s.showOvulation));
  return (day) {
    final phase = DayPlace.of(tracker, day, policy)?.phase;
    // The day of ovulation is not named to somebody who hid it.
    return phase == CyclePhase.ovulation && !ovulation
        ? CyclePhase.follicular
        : phase;
  };
});
