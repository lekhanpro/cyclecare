import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../education/application/article_picks_provider.dart';
import '../../modes/application/conceive_controller.dart';
import '../../modes/domain/conceive_guidance.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_phase_model.dart';
import '../../tracking/domain/life_stage.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../../tracking/domain/symptom_outlook.dart';
import '../domain/story.dart';
import '../domain/story_rules.dart';

/// What came next at this point of past cycles. A dated statement about the
/// days ahead, so it follows the estimate policy: nothing where estimates
/// are paused or turned off, or while the period is later than expected,
/// and no ovulation sign where ovulation is not estimated or hidden.
/// The person's own tags are left out while private sections are hidden.
final symptomOutlookProvider = Provider<List<SymptomOutlook>>((ref) {
  final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (data == null) return const [];
  final policy = ref.watch(estimatePolicyProvider);
  if (!policy.period || policy.pause != EstimatePause.none) return const [];
  final prediction = data.prediction;
  if (prediction != null &&
      !prediction.isTimingUnknown &&
      prediction.isLate) {
    return const [];
  }
  final quiet =
      ref.watch(conceiveChoicesProvider).valueOrNull?.isQuietOn(data.today) ??
      false;
  final ovulation =
      policy.fertility &&
      !quiet &&
      ref.watch(appSettingsSyncProvider.select((s) => s.showOvulation));
  final hidePrivate = ref.watch(logPrivacyProvider);
  return symptomOutlook(
    periods: data.periods,
    logFor: (day) => switch (data.logFor(day)) {
      final log? => visibleLog(log, hidePrivate: hidePrivate),
      null => null,
    },
    today: data.today,
    leaveOut: ovulation ? const {} : ovulationSigns,
  );
});

/// Today's cards.
final storiesProvider = Provider<List<Story>>((ref) {
  final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (data == null) return const [];
  final policy = ref.watch(estimatePolicyProvider);
  final settings = ref.watch(appSettingsSyncProvider);
  final postpartum = ref.watch(postpartumProvider).valueOrNull;
  final paused = policy.stage == LifeStage.postpartum;
  final prediction = policy.period ? data.prediction : null;
  final known = prediction != null && !prediction.isTimingUnknown;
  final late = known && prediction.isLate;

  final choices = ref.watch(conceiveChoicesProvider).valueOrNull;
  final fertility =
      policy.fertility && !(choices?.isQuietOn(data.today) ?? false);

  var phase = known && policy.phases && !late
      ? CyclePhaseModel.fromPrediction(
          prediction,
          today: data.today,
        ).currentPhase
      : null;
  if (phase == CyclePhase.ovulation && !(fertility && settings.showOvulation)) {
    phase = CyclePhase.follicular;
  }
  final starts = [
    for (final period in data.periods)
      if (!calendarDay(period.startDate).isAfter(data.today)) period.startDate,
  ];
  final last = starts.isEmpty
      ? null
      : starts.reduce((a, b) => a.isAfter(b) ? a : b);
  final born = data.preferences.profileBirthYear;
  // Tests are a private section: while it is hidden, no card says one was
  // logged.
  final hidePrivate = ref.watch(logPrivacyProvider);
  DailyLog? shown(DailyLog? log) =>
      log == null ? null : visibleLog(log, hidePrivate: hidePrivate);
  return storiesFor(
    StoryFacts(
      today: data.today,
      policy: policy,
      afterLoss: paused && !(postpartum?.birth ?? false),
      afterBirth: paused && (postpartum?.birth ?? false),
      positiveTest:
          !hidePrivate &&
          policy.stage == LifeStage.tryingToConceive &&
          openPositiveTest(
                periods: data.periods,
                logs: data.logs,
                today: data.today,
                dismissed: choices?.dismissedTest,
              ) !=
              null,
      fertility: fertility,
      phase: phase,
      cycleDay: last == null ? null : calendarDaysBetween(last, data.today) + 1,
      late: late,
      // Only a followed pregnancy with dates has a week. Without them none is
      // made up.
      pregnancyWeek: switch (ref.watch(pregnancyProvider).valueOrNull) {
        final p? when p.isActive && p.dueDate != null => p.weeksPregnant,
        _ => null,
      },
      todayLog: shown(data.logFor(data.today)),
      yesterdayLog: shown(data.logFor(addCalendarDays(data.today, -1))),
      picks: ref.watch(articlePicksProvider),
      hormonal: policy.pause == EstimatePause.hormonal,
      age: born == null ? null : data.today.year - born,
    ),
  );
});

/// Cards opened today, by id. A new day starts with none, and nothing is
/// counted.
class StoriesReadNotifier extends Notifier<Set<String>> {
  static const storageKey = 'cc.stories.read.v1';

  late DateTime _day;

  @override
  Set<String> build() {
    _day = ref.watch(todayProvider);
    _load(_day);
    return const {};
  }

  static String _stamp(DateTime day) => day.toIso8601String().substring(0, 10);

  Future<void> _load(DateTime day) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(storageKey) ?? const <String>[];
    if (day != _day || stored.firstOrNull != _stamp(day)) return;
    state = {...stored.skip(1), ...state};
  }

  Future<void> markRead(String id) async {
    if (state.contains(id)) return;
    state = {...state, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, [_stamp(_day), ...state]);
  }
}

final storiesReadProvider = NotifierProvider<StoriesReadNotifier, Set<String>>(
  StoriesReadNotifier.new,
);
