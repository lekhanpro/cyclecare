import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/date_helpers.dart';
import '../data/cycle_repository.dart';
import '../domain/cycle_analytics.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_prediction_service.dart';
import '../domain/daily_log_validator.dart';

final cycleRepositoryProvider = FutureProvider<CycleRepository>((ref) async {
  final preferences = await SharedPreferences.getInstance();
  return CycleRepository(preferences);
});

final cycleTrackerControllerProvider =
    AsyncNotifierProvider<CycleTrackerController, CycleTrackerState>(
      CycleTrackerController.new,
    );

/// Derived analytics for the current data set.
///
/// Null while the tracker is still loading, so screens can show a skeleton
/// without special-casing an empty analytics object.
final cycleAnalyticsProvider = Provider<CycleAnalytics?>((ref) {
  final state = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  return state?.analytics;
});

class CycleTrackerState {
  const CycleTrackerState({
    required this.periods,
    required this.logs,
    required this.preferences,
    required this.prediction,
    required this.selectedDate,
  });

  final List<CycleEvent> periods;
  final List<DailyLog> logs;
  final CyclePreferences preferences;
  final CyclePrediction? prediction;
  final DateTime selectedDate;

  DailyLog? logFor(DateTime date) {
    final target = dateOnly(date);
    for (final log in logs) {
      if (dateOnly(log.date) == target) {
        return log;
      }
    }
    return null;
  }

  bool hasLogFor(DateTime date) => logFor(date) != null;

  CycleEvent? periodFor(DateTime date) {
    final target = dateOnly(date);
    for (final period in periods) {
      final end = period.endDate ?? period.startDate;
      if (!target.isBefore(dateOnly(period.startDate)) &&
          !target.isAfter(dateOnly(end))) {
        return period;
      }
    }
    return null;
  }

  DayStatus statusFor(DateTime day) {
    final target = dateOnly(day);
    for (final period in periods) {
      final end = period.endDate ?? period.startDate;
      if (!target.isBefore(dateOnly(period.startDate)) &&
          !target.isAfter(dateOnly(end))) {
        return DayStatus.period;
      }
    }

    final log = logFor(target);
    if (log?.flow != null && log!.flow != FlowIntensity.none) {
      return DayStatus.period;
    }

    final forecast = prediction;
    if (forecast == null) {
      return DayStatus.normal;
    }

    // Ordered by specificity: a single ovulation day beats the fertile window
    // that contains it, and a confirmed forecast beats the softer PMS wash.
    if (isSameDate(target, forecast.ovulationDate)) {
      return DayStatus.ovulation;
    }
    if (!target.isBefore(forecast.fertileWindowStart) &&
        !target.isAfter(forecast.fertileWindowEnd)) {
      return DayStatus.fertile;
    }
    if (!target.isBefore(forecast.nextPeriodStart) &&
        !target.isAfter(forecast.nextPeriodEnd)) {
      return DayStatus.predictedPeriod;
    }

    // Projected cycles beyond the next one, so scrolling the calendar forward
    // keeps showing predictions instead of falling off a cliff after one month.
    for (final cycle in forecast.upcomingCycles) {
      if (isSameDate(target, cycle.ovulationDate)) {
        return DayStatus.ovulation;
      }
      if (!target.isBefore(cycle.periodStart) &&
          !target.isAfter(cycle.periodEnd)) {
        return DayStatus.predictedPeriod;
      }
      if (!target.isBefore(cycle.fertileWindowStart) &&
          !target.isAfter(cycle.fertileWindowEnd)) {
        return DayStatus.fertile;
      }
      if (!target.isBefore(cycle.pmsWindowStart) &&
          !target.isAfter(cycle.pmsWindowEnd)) {
        return DayStatus.pms;
      }
    }

    if (forecast.isPmsOn(target)) {
      return DayStatus.pms;
    }

    return DayStatus.normal;
  }

  /// Derived statistics over the same data.
  ///
  /// Built on demand rather than stored on the state: it is pure, cheap, and
  /// keeping it out of the state object means a log edit can't leave a stale
  /// copy of the analytics behind.
  CycleAnalytics get analytics =>
      CycleAnalytics(periods: periods, logs: logs, preferences: preferences);

  CycleTrackerState copyWith({
    List<CycleEvent>? periods,
    List<DailyLog>? logs,
    CyclePreferences? preferences,
    CyclePrediction? prediction,
    DateTime? selectedDate,
  }) {
    return CycleTrackerState(
      periods: periods ?? this.periods,
      logs: logs ?? this.logs,
      preferences: preferences ?? this.preferences,
      prediction: prediction ?? this.prediction,
      selectedDate: selectedDate ?? this.selectedDate,
    );
  }
}

class CycleTrackerController extends AsyncNotifier<CycleTrackerState> {
  final _predictionService = const CyclePredictionService();

  @override
  Future<CycleTrackerState> build() async {
    final repository = await ref.watch(cycleRepositoryProvider.future);
    final periods = repository.loadPeriods();
    final preferences = repository.loadPreferences();
    final logs = repository.loadLogs();
    return _buildState(
      periods: periods,
      logs: logs,
      preferences: preferences,
      selectedDate: DateTime.now(),
    );
  }

  Future<void> selectDate(DateTime date) async {
    final current = await future;
    state = AsyncData(current.copyWith(selectedDate: dateOnly(date)));
  }

  /// Saves [log], replacing any log for the same day.
  ///
  /// Throws [InvalidDailyLogException] without writing anything when the log
  /// fails [DailyLogValidator], so storage never holds a value a backup
  /// restore would reject.
  Future<void> saveLog(DailyLog log) async {
    final issues = DailyLogValidator.validate(log);
    if (issues.isNotEmpty) throw InvalidDailyLogException(issues);
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    final target = dateOnly(log.date);
    final logs = [
      for (final existing in current.logs)
        if (dateOnly(existing.date) != target) existing,
      log.copyWith(date: target),
    ]..sort((a, b) => b.date.compareTo(a.date));
    await repository.saveLogs(logs);
    state = AsyncData(current.copyWith(logs: logs, selectedDate: target));
  }

  Future<void> deleteLog(DateTime date) async {
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    final target = dateOnly(date);
    final logs = [
      for (final existing in current.logs)
        if (dateOnly(existing.date) != target) existing,
    ];
    await repository.saveLogs(logs);
    state = AsyncData(current.copyWith(logs: logs, selectedDate: target));
  }

  Future<void> logPeriodStart(DateTime startDate) async {
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    final start = dateOnly(startDate);
    final event = CycleEvent(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      startDate: start,
    );
    final periods = [event, ...current.periods]
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    await repository.savePeriods(periods);
    state = AsyncData(
      _buildState(
        periods: periods,
        logs: current.logs,
        preferences: current.preferences,
        selectedDate: start,
      ),
    );
  }

  Future<void> upsertPeriod({
    required DateTime startDate,
    required DateTime? endDate,
    FlowIntensity flow = FlowIntensity.medium,
    List<String> symptoms = const [],
    String notes = '',
    String? existingId,
    bool? excludeFromPredictions,
    String? predictionExclusionReason,
  }) async {
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    final start = dateOnly(startDate);
    final end = endDate == null ? null : dateOnly(endDate);
    final previous = current.periods
        .where((event) => event.id == existingId)
        .firstOrNull;
    final event = CycleEvent(
      id: existingId ?? DateTime.now().microsecondsSinceEpoch.toString(),
      startDate: start,
      endDate: end != null && end.isBefore(start) ? start : end,
      flow: flow,
      symptoms: symptoms,
      notes: notes,
      excludeFromPredictions:
          excludeFromPredictions ?? previous?.excludeFromPredictions ?? false,
      predictionExclusionReason: excludeFromPredictions == false
          ? null
          : excludeFromPredictions != null
          ? predictionExclusionReason
          : previous?.predictionExclusionReason,
    );
    final periods = [
      for (final existing in current.periods)
        if (existing.id != event.id) existing,
      event,
    ]..sort((a, b) => b.startDate.compareTo(a.startDate));
    await repository.savePeriods(periods);
    state = AsyncData(
      _buildState(
        periods: periods,
        logs: current.logs,
        preferences: current.preferences,
        selectedDate: start,
      ),
    );
  }

  Future<void> deletePeriod(String id) async {
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    final periods = [
      for (final period in current.periods)
        if (period.id != id) period,
    ];
    await repository.savePeriods(periods);
    state = AsyncData(
      _buildState(
        periods: periods,
        logs: current.logs,
        preferences: current.preferences,
        selectedDate: current.selectedDate,
      ),
    );
  }

  Future<void> updatePreferences(CyclePreferences preferences) async {
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    await repository.savePreferences(preferences);
    state = AsyncData(
      _buildState(
        periods: current.periods,
        logs: current.logs,
        preferences: preferences,
        selectedDate: current.selectedDate,
      ),
    );
  }

  Future<void> completeOnboarding({
    required DateTime? lastPeriodStart,
    required int cycleLength,
    required int periodLength,
    TrackingGoal? goal,
    String? profileName,
    int? profileBirthYear,
    bool? periodReminderEnabled,
    bool? ovulationReminderEnabled,
    bool? dailyLogReminderEnabled,
    bool? pillReminderEnabled,
  }) async {
    final current = await future;
    final repository = await ref.read(cycleRepositoryProvider.future);
    final submittedName = profileName?.trim();
    final preferences = current.preferences.copyWith(
      averageCycleLength: cycleLength,
      averagePeriodLength: periodLength,
      goal: goal,
      profileName:
          submittedName == null ||
              (submittedName.isEmpty &&
                  current.preferences.profileName.isNotEmpty)
          ? current.preferences.profileName
          : submittedName,
      profileBirthYear: profileBirthYear,
      periodReminderEnabled: periodReminderEnabled,
      ovulationReminderEnabled: ovulationReminderEnabled,
      dailyLogReminderEnabled: dailyLogReminderEnabled,
      pillReminderEnabled: pillReminderEnabled,
      onboardingCompleted: true,
    );

    final periods = current.periods.toList();
    DateTime? selectedDate;
    var addedPeriod = false;
    if (lastPeriodStart != null) {
      final start = dateOnly(lastPeriodStart);
      selectedDate = start;
      final alreadyRecorded = periods.any(
        (period) => dateOnly(period.startDate) == start,
      );
      if (!alreadyRecorded) {
        periods.add(
          CycleEvent(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            startDate: start,
          ),
        );
        periods.sort((a, b) => b.startDate.compareTo(a.startDate));
        addedPeriod = true;
      }
    }

    // Existing health records remain authoritative. When a date was supplied,
    // save the additive period first and the onboarding completion flag last,
    // so a retry never replaces history or creates a duplicate day.
    if (addedPeriod) await repository.savePeriods(periods);
    await repository.savePreferences(preferences);
    state = AsyncData(
      _buildState(
        periods: periods,
        logs: current.logs,
        preferences: preferences,
        selectedDate: selectedDate ?? current.selectedDate,
      ),
    );
  }

  Future<String> exportJson() async {
    final repository = await ref.read(cycleRepositoryProvider.future);
    return repository.exportJson();
  }

  Future<void> deleteAllData() async {
    final repository = await ref.read(cycleRepositoryProvider.future);
    await repository.deleteAll();
    state = AsyncData(
      _buildState(
        periods: const [],
        logs: const [],
        preferences: const CyclePreferences(),
        selectedDate: DateTime.now(),
      ),
    );
  }

  CycleTrackerState _buildState({
    required List<CycleEvent> periods,
    required List<DailyLog> logs,
    required CyclePreferences preferences,
    required DateTime selectedDate,
  }) {
    final prediction = _predictionService.buildPrediction(
      periods: periods,
      preferences: preferences,
      // LH tests and temperature rises personalise the luteal length and
      // can date this cycle's ovulation.
      logs: logs,
    );
    return CycleTrackerState(
      periods: periods,
      logs: logs,
      preferences: preferences,
      prediction: prediction,
      selectedDate: dateOnly(selectedDate),
    );
  }
}
