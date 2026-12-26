import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/date_helpers.dart';
import '../../health/application/health_controller.dart'
    show myConditionsProvider;
import '../data/cycle_repository.dart';
import '../domain/cycle_analytics.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_prediction_service.dart';
import '../domain/daily_log_patch.dart';
import '../domain/daily_log_validator.dart';
import '../domain/estimate_change.dart';
import '../domain/life_stage.dart';
import '../domain/ovulation_signals.dart';
import '../domain/period_editing.dart';
import 'life_stage_provider.dart';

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
  CycleTrackerState({
    required this.periods,
    required this.logs,
    required this.preferences,
    required this.prediction,
    required this.selectedDate,
    DateTime? today,
    this.merges = const PeriodMergeRecord(),
    this.unreadable = const [],
    this.context = const PredictionContext(),
    this.estimateChange,
  }) : today = calendarDay(today ?? DateTime.now());

  /// Newest first.
  final List<CycleEvent> periods;
  final List<DailyLog> logs;
  final CyclePreferences preferences;
  final CyclePrediction? prediction;
  final DateTime selectedDate;

  /// The day this state was worked out for.
  final DateTime today;

  /// Periods merged on load. Show [PeriodMergeRecord.merges] once while
  /// [PeriodMergeRecord.seen] is false.
  final PeriodMergeRecord merges;

  /// Stored records this version could not read. They are kept, and exported.
  final List<QuarantinedRecord> unreadable;

  /// What [prediction] was told besides the records. Pass it on to anything
  /// that builds its own forecast, so the two agree.
  final PredictionContext context;

  /// Why the estimate last moved, or null when it has not yet.
  final EstimateChange? estimateChange;

  /// Days are looked up by the hundred when the calendar draws, so both kinds
  /// of record are indexed once per state.
  late final Map<int, DailyLog> _logsByDay = {
    // The first of two logs for one day wins, as it always has.
    for (final log in logs.reversed) _dayKey(log.date): log,
  };
  late final Map<int, CycleEvent> _periodsByDay = {
    for (final period in periods.reversed)
      for (final day in calendarDayRange(
        period.startDate,
        period.lastRecordedDay,
      ))
        _dayKey(day): period,
  };

  static int _dayKey(DateTime day) =>
      day.year * 10000 + day.month * 100 + day.day;

  DailyLog? logFor(DateTime date) => _logsByDay[_dayKey(date)];

  /// Whether anything was recorded that day. A blank entry is not a check-in.
  bool hasLogFor(DateTime date) => logFor(date)?.hasObservations ?? false;

  /// The recorded period covering [date]. Expected days are not included.
  CycleEvent? periodFor(DateTime date) => _periodsByDay[_dayKey(date)];

  int get _usualPeriodLength =>
      prediction?.averagePeriodLength ?? preferences.averagePeriodLength;

  /// The period going on today, or ended today. Null otherwise.
  late final ActivePeriod? activePeriod = ActivePeriod.of(
    periods,
    today: today,
    usualLength: _usualPeriodLength,
  );

  /// Days the latest period probably still covers. An estimate.
  late final Set<int> _expectedDays = {
    if (periods.isNotEmpty)
      for (final day in ActivePeriod.expectedDaysOf(
        periods.reduce((a, b) => a.startDate.isAfter(b.startDate) ? a : b),
        _usualPeriodLength,
      ))
        _dayKey(day),
  };

  /// True for a day of the latest period that is expected but not recorded.
  bool isExpectedPeriodDay(DateTime day) =>
      periodFor(day) == null && _expectedDays.contains(_dayKey(day));

  /// How [day] is marked. Records come first and are always shown; estimates
  /// only as far as [policy] allows. Screens read this through
  /// [dayStatusProvider], which supplies the policy.
  DayStatus statusFor(DateTime day, {EstimatePolicy? policy}) {
    final target = dateOnly(day);
    if (periodFor(target) != null) return DayStatus.period;
    final flow = logFor(target)?.flow;
    if (flow == FlowIntensity.spotting) return DayStatus.spotting;
    if (flow != null && flow != FlowIntensity.none) return DayStatus.period;

    final allowed = policy ??
        resolveEstimatePolicy(
          goal: preferences.goal,
          pregnancyActive: false,
          postpartum: false,
          hormonalContraception: false,
          predictPeriods: true,
        );
    if (allowed.period && _expectedDays.contains(_dayKey(target))) {
      return DayStatus.predictedPeriod;
    }

    final forecast = prediction;
    if (forecast == null || forecast.isTimingUnknown) return DayStatus.normal;

    bool within(DateTime from, DateTime to) =>
        !target.isBefore(from) && !target.isAfter(to);

    // Ordered by specificity: a single ovulation day beats the fertile window
    // that contains it, and a period estimate beats the softer PMS wash.
    if (allowed.fertility) {
      if (isSameDate(target, forecast.ovulationDate)) {
        return DayStatus.ovulation;
      }
      if (within(
        forecast.likelyFertileStart ?? forecast.fertileWindowStart,
        forecast.likelyFertileEnd ?? forecast.fertileWindowEnd,
      )) {
        return DayStatus.fertile;
      }
      if (within(forecast.fertileWindowStart, forecast.fertileWindowEnd)) {
        return DayStatus.fertilePossible;
      }
    }
    if (allowed.period &&
        within(forecast.nextPeriodStart, forecast.nextPeriodEnd)) {
      return DayStatus.predictedPeriod;
    }

    // Projected cycles beyond the next one, so scrolling the calendar forward
    // keeps showing predictions instead of falling off a cliff after one month.
    for (final cycle in forecast.upcomingCycles) {
      if (allowed.fertility && isSameDate(target, cycle.ovulationDate)) {
        return DayStatus.ovulation;
      }
      if (allowed.period && within(cycle.periodStart, cycle.periodEnd)) {
        return DayStatus.predictedPeriod;
      }
      if (allowed.fertility &&
          within(cycle.fertileWindowStart, cycle.fertileWindowEnd)) {
        return within(cycle.likelyFertileStart, cycle.likelyFertileEnd)
            ? DayStatus.fertile
            : DayStatus.fertilePossible;
      }
      if (allowed.phases && within(cycle.pmsWindowStart, cycle.pmsWindowEnd)) {
        return DayStatus.pms;
      }
    }
    if (allowed.phases && forecast.isPmsOn(target)) return DayStatus.pms;

    return DayStatus.normal;
  }

  /// Derived statistics over the same data.
  late final CycleAnalytics analytics = CycleAnalytics(
    periods: periods,
    logs: logs,
    preferences: preferences,
  );

  CycleTrackerState copyWith({DateTime? selectedDate}) => CycleTrackerState(
    periods: periods,
    logs: logs,
    preferences: preferences,
    prediction: prediction,
    selectedDate: selectedDate ?? this.selectedDate,
    today: today,
    merges: merges,
    unreadable: unreadable,
    context: context,
    estimateChange: estimateChange,
  );
}

/// What saving a log did beyond the log itself.
class LogSaveResult {
  const LogSaveResult({this.log, this.periodChange, this.offer});

  /// The day as stored, or null when nothing is recorded for it any more.
  final DailyLog? log;

  /// Set when the bleeding logged started or extended a period. Tell the
  /// person, with an undo ([CycleTrackerController.undoPeriodChange]).
  final PeriodChange? periodChange;

  /// Set when there is something to ask instead.
  final PeriodOffer? offer;
}

class CycleTrackerController extends AsyncNotifier<CycleTrackerState> {
  final _predictionService = const CyclePredictionService();

  /// The end of the queue. Every read-change-write runs after the one before
  /// it, so two quick saves can never overwrite each other.
  Future<void> _tail = Future.value();

  /// Null while the selected day simply follows today.
  DateTime? _selected;

  int _idCounter = 0;

  /// False between a dispose and the next build. The day or a setting can
  /// change after the screen that held this is gone.
  bool _alive = false;

  /// The last forecast and what it was built from. Most saves (water, mood,
  /// notes) cannot change it.
  (String, List<CycleEvent>, CyclePrediction?)? _lastForecast;

  @override
  Future<CycleTrackerState> build() {
    final opening = ref.watch(cycleRepositoryProvider.future);
    // Not watched: a rebuild would reload storage and drop the selected day.
    _alive = true;
    ref.onDispose(() => _alive = false);
    void changed(Object? _, Object? __) => unawaited(_refresh());
    ref.listen(todayProvider, changed);
    ref.listen(myConditionsProvider, changed);
    ref.listen(hormoneSpanProvider, changed);
    return _enqueue(() async {
      final repository = await opening;
      await repository.recoverQuarantined();
      await _mergeRepeatedStarts(repository);
      return _compose(repository);
    });
  }

  Future<T> _enqueue<T>(Future<T> Function() work) async {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    await previous;
    try {
      return await work();
    } finally {
      done.complete();
    }
  }

  /// Runs [work] in the queue against storage, which is always the latest
  /// truth, and publishes the result whether or not [work] succeeded.
  Future<T> _write<T>(Future<T> Function(CycleRepository repository) work) =>
      _enqueue(() async {
        final repository = await ref.read(cycleRepositoryProvider.future);
        try {
          return await work(repository);
        } finally {
          if (_alive) {
            final next = await _compose(repository);
            if (_alive) state = AsyncData(next);
          }
        }
      });

  /// Several changes to the records as one, for an import.
  Future<T> transact<T>(
    Future<T> Function(CycleRepository repository) work,
  ) => _write(work);

  Future<void> _refresh() => _enqueue(() async {
    if (!_alive) return;
    final repository = await ref.read(cycleRepositoryProvider.future);
    if (!_alive) return;
    final next = await _compose(repository);
    if (_alive) state = AsyncData(next);
  });

  DateTime get _today => ref.read(todayProvider);

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}${_idCounter++ % 1000}';

  Future<void> selectDate(DateTime date) async {
    final current = await future;
    final day = dateOnly(date);
    _selected = day == _today ? null : day;
    state = AsyncData(current.copyWith(selectedDate: day));
  }

  // ── Daily logs ────────────────────────────────────────────────────────────

  /// Saves [log] for its day. The selected day does not change.
  ///
  /// With [base], the day as it was when editing began, only what changed
  /// between the two is written over the latest stored log. Forms must pass
  /// it. Without it the whole day is replaced.
  ///
  /// Throws [InvalidDailyLogException] without writing anything when a value
  /// fails [DailyLogValidator] or the day is in the future.
  Future<LogSaveResult> saveLog(DailyLog log, {DailyLog? base}) => patchLog(
    log.date,
    (latest) => base == null
        ? log
        : mergeLogEdits(base: base, edited: log, latest: latest),
  );

  /// Changes one day through [edit], which gets the latest stored log (blank
  /// when there is none). A day left with nothing recorded is removed.
  Future<LogSaveResult> patchLog(
    DateTime date,
    DailyLog Function(DailyLog latest) edit,
  ) => _write((repository) async {
    final day = dateOnly(date);
    final stored = repository.loadLogs();
    final existing = stored
        .where((log) => isSameDate(log.date, day))
        .firstOrNull;
    final latest = existing ?? DailyLog(date: day);
    final next = edit(latest).copyWith(date: day);
    // A value stored by an older version must not block an unrelated change.
    final known = DailyLogValidator.validate(latest).toSet();
    final issues = DailyLogValidator.validate(
      next,
      today: _today,
    ).where((issue) => !known.contains(issue)).toList();
    if (issues.isNotEmpty) throw InvalidDailyLogException(issues);

    final keep = next.hasObservations;
    if (!keep && existing == null) return const LogSaveResult();
    await repository.saveLogs(
      [
        for (final log in stored)
          if (!isSameDate(log.date, day)) log,
        if (keep) next,
      ]..sort((a, b) => b.date.compareTo(a.date)),
    );
    final link = next.flow == latest.flow
        ? null
        : await _linkBleeding(repository, day, latest.flow, next.flow);
    return LogSaveResult(
      log: keep ? next : null,
      periodChange: link?.edit?.change,
      offer: link?.offer,
    );
  });

  Future<void> deleteLog(DateTime date) => _write((repository) async {
    await repository.saveLogs([
      for (final log in repository.loadLogs())
        if (!isSameDate(log.date, date)) log,
    ]);
  });

  Future<({PeriodEdit? edit, PeriodOffer? offer})> _linkBleeding(
    CycleRepository repository,
    DateTime day,
    FlowIntensity? before,
    FlowIntensity? after,
  ) async {
    const nothing = (edit: null, offer: null);
    final stage = await ref.read(bleedingContextProvider.future);
    // Bleeding in pregnancy is never a period.
    if (stage == BleedingContext.pregnant ||
        repository.loadPreferences().goal == TrackingGoal.pregnancy) {
      return nothing;
    }
    final link = _book(repository).linkBleeding(
      day,
      after,
      hadBleeding: before != null && before.intensity > 1,
    );
    final edit = link.edit;
    if (edit == null) return link;
    // Bleeding after a birth or loss is not a period until the person says so.
    if (stage == BleedingContext.postpartum &&
        edit.change.outcome == PeriodOutcome.started) {
      return (edit: null, offer: PeriodOffer(PeriodOfferKind.start, day));
    }
    await repository.savePeriods(edit.periods);
    return link;
  }

  // ── Periods ───────────────────────────────────────────────────────────────

  PeriodBook _book(CycleRepository repository) =>
      PeriodBook(repository.loadPeriods(), today: _today, newId: _newId);

  Future<PeriodChange> _editPeriods(
    PeriodEdit Function(PeriodBook book) edit,
  ) => _write((repository) async {
    final result = edit(_book(repository));
    if (result.change.changed) await repository.savePeriods(result.periods);
    return result.change;
  });

  /// Records that bleeding started on [date], or continues the period it
  /// belongs to. When the outcome is [PeriodOutcome.needsDecision] nothing was
  /// saved: ask, then call again with [decision].
  Future<PeriodChange> startPeriod(
    DateTime date, {
    PeriodDecision? decision,
    FlowIntensity flow = FlowIntensity.medium,
  }) => _saidPeriod(
    _editPeriods((book) => book.start(date, decision: decision, flow: flow)),
  );

  /// Bleeding from a file whose period the person named with a change.
  final _named = Expando<String>();

  /// The person said [edit]'s day is a period. When it joined bleeding a file
  /// brought in after a birth or loss, that bleeding is a period now too.
  Future<PeriodChange> _saidPeriod(Future<PeriodChange> edit) async {
    final change = await edit;
    final id = change.period?.id;
    if (id == null) return change;
    final ended = await ref.read(postpartumProvider.future);
    if (ended != null && ended.notReturns.contains(id)) {
      await ref.read(postpartumProvider.notifier).removeNotReturns({id});
      _named[change] = id;
    }
    return change;
  }

  /// The same as [startPeriod].
  Future<PeriodChange> logPeriodStart(DateTime date) => startPeriod(date);

  /// Records [date] as the last day of the current or most recent period.
  Future<PeriodChange> endPeriod(DateTime date) =>
      _editPeriods((book) => book.end(date));

  Future<PeriodChange> setPeriodDay(
    DateTime date,
    bool isPeriod, {
    PeriodDecision? decision,
  }) {
    final edit = _editPeriods(
      (book) => book.setDay(date, isPeriod, decision: decision),
    );
    return isPeriod ? _saidPeriod(edit) : edit;
  }

  /// Makes the recorded period days between [from] and [to] exactly [days].
  /// For painting on the calendar; pass the first and last day that could be
  /// tapped so history outside the view is untouched.
  Future<PeriodChange> replacePeriodDays(
    Set<DateTime> days, {
    DateTime? from,
    DateTime? to,
    PeriodDecision? decision,
  }) => _editPeriods(
    (book) => book.replaceDays(days, from: from, to: to, decision: decision),
  );

  /// Applies what was painted on the calendar to the periods stored at the
  /// moment of writing. See [PeriodBook.paintDays].
  Future<PeriodChange> paintPeriodDays({
    required Set<DateTime> added,
    required Set<DateTime> removed,
    DateTime? from,
    DateTime? to,
    PeriodDecision? decision,
  }) => _editPeriods(
    (book) => book.paintDays(
      added: added,
      removed: removed,
      from: from,
      to: to,
      decision: decision,
    ),
  );

  /// Takes back any change these methods returned. False when the period was
  /// edited again since, in which case nothing changes.
  Future<bool> undoPeriodChange(PeriodChange change) async {
    final undone = await _write((repository) async {
      final edit = _book(repository).undo(change);
      if (edit == null) return false;
      if (edit.change.changed) await repository.savePeriods(edit.periods);
      return true;
    });
    final named = _named[change];
    if (undone && named != null) {
      await ref.read(postpartumProvider.notifier).addNotReturns({named});
    }
    return undone;
  }

  /// Saves explicit dates from the period editor. Overlapping periods are
  /// joined.
  Future<PeriodChange> upsertPeriod({
    required DateTime startDate,
    required DateTime? endDate,
    FlowIntensity flow = FlowIntensity.medium,
    List<String> symptoms = const [],
    String notes = '',
    String? existingId,
    bool? excludeFromPredictions,
    String? predictionExclusionReason,
  }) => _write((repository) async {
    final previous = repository
        .loadPeriods()
        .where((event) => event.id == existingId)
        .firstOrNull;
    final edit = _book(repository).put(
      CycleEvent(
        id: existingId ?? _newId(),
        startDate: startDate,
        endDate: endDate,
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
        confirmedThrough: previous?.confirmedThrough,
        lengthConfirmed: previous?.lengthConfirmed ?? false,
      ),
    );
    if (edit.change.changed) await repository.savePeriods(edit.periods);
    return edit.change;
  });

  Future<PeriodChange> deletePeriod(String id) =>
      _editPeriods((book) => book.remove(id));

  /// The answer to "Did you miss a period here?" for a long gap: it really
  /// was that long.
  Future<void> confirmCycleLength(String periodId, {bool confirmed = true}) =>
      _write((repository) async {
        await repository.savePeriods([
          for (final period in repository.loadPeriods())
            period.id == periodId
                ? period.copyWith(lengthConfirmed: confirmed)
                : period,
        ]);
      });

  /// "Not yet": no period has come up to and including today.
  Future<void> confirmNoPeriodYet() =>
      _write((repository) => repository.saveNotYet(_today));

  /// Joins starts an earlier version recorded twice for one bleed. The
  /// originals are stored first, so the merge can be shown and undone.
  Future<void> _mergeRepeatedStarts(CycleRepository repository) async {
    final record = repository.loadPeriodMerges();
    final result = _book(repository).mergeRepeats(keepApart: record.keepApart);
    if (result.merges.isEmpty) return;
    await repository.savePeriodMerges(
      PeriodMergeRecord(
        merges: [if (!record.seen) ...record.merges, ...result.merges],
        seen: false,
        keepApart: record.keepApart,
      ),
    );
    await repository.savePeriods(result.periods);
  }

  /// The person has read about the merged periods.
  Future<void> acknowledgePeriodMerges() => _write((repository) async {
    final record = repository.loadPeriodMerges();
    await repository.savePeriodMerges(
      PeriodMergeRecord(
        merges: record.merges,
        keepApart: record.keepApart,
      ),
    );
  });

  /// Puts merged periods back as they were and never merges them again.
  /// A period edited since the merge is left alone.
  Future<void> undoPeriodMerges() => _write((repository) async {
    final record = repository.loadPeriodMerges();
    final keepApart = {...record.keepApart};
    for (final merge in record.merges) {
      final edit = _book(repository).undo(
        PeriodChange(
          outcome: PeriodOutcome.updated,
          before: merge.originals,
          after: [merge.kept],
        ),
      );
      if (edit == null) continue;
      keepApart.addAll(merge.originals.map((event) => event.id));
      await repository.savePeriods(edit.periods);
    }
    await repository.savePeriodMerges(PeriodMergeRecord(keepApart: keepApart));
  });

  // ── Settings and onboarding ───────────────────────────────────────────────

  Future<void> updatePreferences(CyclePreferences preferences) =>
      _write((repository) => repository.savePreferences(preferences));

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
  }) => _write((repository) async {
    final current = repository.loadPreferences();
    final submittedName = profileName?.trim();
    final preferences = current.copyWith(
      averageCycleLength: cycleLength,
      averagePeriodLength: periodLength,
      goal: goal,
      profileName:
          submittedName == null ||
              (submittedName.isEmpty && current.profileName.isNotEmpty)
          ? current.profileName
          : submittedName,
      profileBirthYear: profileBirthYear,
      periodReminderEnabled: periodReminderEnabled,
      ovulationReminderEnabled: ovulationReminderEnabled,
      dailyLogReminderEnabled: dailyLogReminderEnabled,
      pillReminderEnabled: pillReminderEnabled,
      onboardingCompleted: true,
    );
    // The period is saved first and the completion flag last, so a retry
    // never replaces history or records a day twice.
    if (lastPeriodStart != null) {
      final edit = _book(repository).start(lastPeriodStart);
      if (edit.change.changed) await repository.savePeriods(edit.periods);
    }
    await repository.savePreferences(preferences);
  });

  Future<String> exportJson() async {
    final repository = await ref.read(cycleRepositoryProvider.future);
    return repository.exportJson();
  }

  Future<void> deleteAllData() => _write((repository) async {
    await repository.deleteAll();
    _selected = null;
  });

  // ── State ─────────────────────────────────────────────────────────────────

  Future<CycleTrackerState> _compose(CycleRepository repository) async {
    final today = _today;
    final periods = repository.loadPeriods();
    final logs = repository.loadLogs();
    final preferences = repository.loadPreferences();
    final hormones = ref.read(hormoneSpanProvider).valueOrNull;
    final context = PredictionContext(
      notYetOn: repository.loadNotYet(),
      polycystic: ref.read(myConditionsProvider).contains('pcos'),
      hormonesFrom: hormones?.from,
      hormonesUntil: hormones?.until,
    );
    final prediction = _forecast(periods, logs, preferences, today, context);
    return CycleTrackerState(
      periods: periods,
      logs: logs,
      preferences: preferences,
      prediction: prediction,
      selectedDate: _selected ?? today,
      today: today,
      merges: repository.loadPeriodMerges(),
      unreadable: repository.loadQuarantined(),
      context: context,
      estimateChange: await _trackEstimate(
        repository,
        prediction,
        periods,
        preferences,
        today,
      ),
    );
  }

  CyclePrediction? _forecast(
    List<CycleEvent> periods,
    List<DailyLog> logs,
    CyclePreferences preferences,
    DateTime today,
    PredictionContext context,
  ) {
    final basis = [
      today,
      jsonEncode(preferences.toJson()),
      context.notYetOn,
      context.polycystic,
      context.hormonesFrom,
      context.hormonesUntil,
      for (final log in logs)
        if (log.ovulationTest != null || isUndisturbedReading(log))
          '${log.date} ${log.ovulationTest} ${log.temperatureCelsius} '
              '${log.temperatureContext}',
    ].join('|');
    final last = _lastForecast;
    if (last != null && last.$1 == basis && identical(last.$2, periods)) {
      return last.$3;
    }
    final prediction = _predictionService.buildPrediction(
      periods: periods,
      preferences: preferences,
      logs: logs,
      referenceDate: today,
      context: context,
    );
    _lastForecast = (basis, periods, prediction);
    return prediction;
  }

  /// Compares the estimate with the last one shown and stores it when it
  /// moved, so the reason survives a restart.
  Future<EstimateChange?> _trackEstimate(
    CycleRepository repository,
    CyclePrediction? prediction,
    List<CycleEvent> periods,
    CyclePreferences preferences,
    DateTime today,
  ) async {
    if (prediction == null || prediction.isTimingUnknown) return null;
    final now = EstimateSnapshot.of(
      prediction,
      today: today,
      lastStart: periods
          .where((period) => !period.startDate.isAfter(today))
          .map((period) => period.startDate)
          .reduce((a, b) => a.isAfter(b) ? a : b),
      periods: periods,
      preferences: preferences,
    );
    final stored = repository.loadEstimate();
    final last = EstimateSnapshot.fromJson(stored?['current']);
    final before = EstimateSnapshot.fromJson(stored?['previous']);
    final moved = last == null || !last.sameDates(now);
    if (moved) {
      try {
        await repository.saveEstimate({
          'current': now.toJson(),
          'previous': last?.toJson(),
        });
      } catch (_) {
        // An explanation is not worth failing a save for.
      }
    }
    final from = moved ? last : before;
    final to = moved ? now : last;
    return from == null ? null : EstimateChange.between(from, to);
  }
}
