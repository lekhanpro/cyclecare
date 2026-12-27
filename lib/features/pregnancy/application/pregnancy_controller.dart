import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../stages/application/antenatal_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../domain/pregnancy_state.dart';
import 'appointments_controller.dart';
import 'postpartum_records_controller.dart';
import 'pregnancy_lists_controller.dart';

/// Reason stored on periods whose following gap was a pregnancy.
const String pregnancyExclusionReason = 'Pregnancy';

final pregnancyProvider =
    AsyncNotifierProvider<PregnancyNotifier, PregnancyState>(
      PregnancyNotifier.new,
    );

/// The one pregnancy state.
///
/// Turning it on sets the tracking goal to pregnancy; ending it, or moving the
/// goal elsewhere, turns it off. Dates only change when the person edits them.
class PregnancyNotifier extends AsyncNotifier<PregnancyState> {
  static const _activeKey = 'cc.preg.active';
  static const _dueDateKey = 'cc.preg.dueDate';
  static const _datingKey = 'cc.preg.dating';
  static const _datingDateKey = 'cc.preg.datingDate';
  static const _previousGoalKey = 'cc.preg.previousGoal';

  /// Set when a pregnancy ended, so the next one starts with fresh lists.
  static const _endedKey = 'cc.preg.ended';

  /// Set while this notifier changes the goal itself.
  bool _changingGoal = false;

  @override
  Future<PregnancyState> build() async {
    final today = ref.watch(todayProvider);
    ref.listen(cycleTrackerControllerProvider, (previous, next) {
      _onGoal(previous?.valueOrNull, next.valueOrNull);
    }, fireImmediately: true);
    final prefs = await SharedPreferences.getInstance();
    return PregnancyState(
      isActive: prefs.getBool(_activeKey) ?? false,
      dueDate: _date(prefs.getString(_dueDateKey)),
      dating: PregnancyDating.fromName(prefs.getString(_datingKey)),
      datingDate: _date(prefs.getString(_datingDateKey)),
      today: today,
    );
  }

  static DateTime? _date(String? raw) {
    final parsed = raw == null ? null : DateTime.tryParse(raw);
    return parsed == null ? null : calendarDay(parsed);
  }

  Future<void> _onGoal(
    CycleTrackerState? before,
    CycleTrackerState? now,
  ) async {
    if (now == null || _changingGoal) return;
    final goal = now.preferences.goal;
    if (before?.preferences.goal == goal) return;
    final PregnancyState current;
    try {
      current = await future;
    } catch (_) {
      return;
    }
    if (!current.isActive || goal == TrackingGoal.pregnancy) return;
    if (before == null) {
      // An install from before the two were linked: the pregnancy wins.
      await _setGoal(TrackingGoal.pregnancy);
    } else {
      // The goal was moved elsewhere (or everything was erased): follow it.
      await _switchOff();
    }
  }

  /// Starts a pregnancy, or changes the dates of the current one.
  Future<void> activate(
    DateTime dueDate, {
    PregnancyDating dating = PregnancyDating.dueDate,
    DateTime? datingDate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final starting = !((await future).isActive);
    final due = calendarDay(dueDate);
    final basis = calendarDay(datingDate ?? dueDate);
    if (!await prefs.setString(_dueDateKey, due.toIso8601String()) ||
        !await prefs.setString(_datingKey, dating.name) ||
        !await prefs.setString(_datingDateKey, basis.toIso8601String()) ||
        !await prefs.setBool(_activeKey, true)) {
      throw StateError('CycleCare could not save your dates.');
    }
    state = AsyncData(
      PregnancyState(
        isActive: true,
        dueDate: due,
        dating: dating,
        datingDate: basis,
        today: ref.read(todayProvider),
      ),
    );
    if (starting) {
      if (prefs.getBool(_endedKey) ?? false) {
        await prefs.remove(_endedKey);
        await ref.read(pregnancyListsProvider.notifier).startNewPregnancy();
        await ref.read(antenatalChoicesProvider.notifier).clearTicks();
      }
      final goal = await _goal();
      if (goal != null && goal != TrackingGoal.pregnancy) {
        await prefs.setString(_previousGoalKey, goal.name);
      } else {
        await prefs.remove(_previousGoalKey);
      }
      await _setGoal(TrackingGoal.pregnancy);
    }
  }

  /// Turned on by mistake: everything goes back to how it was. The dates stay
  /// stored so nothing is lost if this was the mistake.
  Future<void> deactivate() async {
    final previous = (await SharedPreferences.getInstance()).getString(
      _previousGoalKey,
    );
    await _switchOff();
    await _setGoal(
      TrackingGoal.values.where((g) => g.name == previous).firstOrNull ??
          TrackingGoal.trackPeriods,
    );
  }

  /// The baby is here.
  Future<void> endWithBirth(DateTime day) => _end(day, birth: true);

  /// The pregnancy ended. No reason is asked or stored.
  Future<void> endWithoutBirth(DateTime day) => _end(day, birth: false);

  Future<void> _end(DateTime rawDay, {required bool birth}) async {
    final day = calendarDay(rawDay);
    final start = (await future).gestationStart;
    // Estimates pause first, so nothing about a cycle or a baby can appear
    // between the two writes.
    await ref.read(postpartumProvider.notifier).begin(day, birth: birth);
    // Then everything about the week, its picture included, before any other
    // record is touched.
    await _switchOff();
    if (birth) {
      await ref.read(postpartumRecordsProvider.notifier).startAfterBirth(day);
    }
    await (await SharedPreferences.getInstance()).setBool(_endedKey, true);
    await _excludeGap(start, day);
    // Never back to trying to conceive on its own: that is a choice to make
    // again, not a default.
    await _setGoal(TrackingGoal.trackPeriods);
    if (!birth) {
      await ref.read(appointmentsProvider.notifier).silenceUpcoming();
    }
  }

  Future<void> _switchOff() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_activeKey, false)) {
      throw StateError('CycleCare could not save this change.');
    }
    state = AsyncData(PregnancyState(today: ref.read(todayProvider)));
  }

  /// Marks the cycle that contained the pregnancy so its length never reaches
  /// an average. Uses the same per-period exclusion people can set themselves.
  Future<void> _excludeGap(DateTime? gestationStart, DateTime end) async {
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    final before =
        tracker.periods
            .where((p) => !calendarDay(p.startDate).isAfter(end))
            .toList()
          ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    for (final (index, period) in before.indexed) {
      final during =
          gestationStart != null &&
          calendarDaysBetween(gestationStart, period.startDate) >= -3;
      if ((index > 0 && !during) || period.excludeFromPredictions) continue;
      await controller.upsertPeriod(
        existingId: period.id,
        startDate: period.startDate,
        endDate: period.endDate,
        flow: period.flow,
        symptoms: period.symptoms,
        notes: period.notes,
        excludeFromPredictions: true,
        predictionExclusionReason: pregnancyExclusionReason,
      );
    }
    await controller.selectDate(ref.read(todayProvider));
  }

  Future<TrackingGoal?> _goal() async =>
      (await ref.read(cycleTrackerControllerProvider.future)).preferences.goal;

  Future<void> _setGoal(TrackingGoal goal) async {
    final tracker = await ref.read(cycleTrackerControllerProvider.future);
    if (tracker.preferences.goal == goal) return;
    _changingGoal = true;
    try {
      await ref
          .read(cycleTrackerControllerProvider.notifier)
          .updatePreferences(tracker.preferences.copyWith(goal: goal));
    } finally {
      _changingGoal = false;
    }
  }
}
