import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../stages/application/first_period_controller.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/life_stage.dart';
import 'cycle_tracker_controller.dart';

/// The day a pregnancy ended, until a period is recorded after it.
final postpartumProvider =
    AsyncNotifierProvider<PostpartumNotifier, PostpartumState?>(
      PostpartumNotifier.new,
    );

class PostpartumState {
  const PostpartumState({
    required this.since,
    required this.birth,
    this.notReturns = const {},
  });

  final DateTime since;

  /// False after a loss. Nothing about a baby may be shown then.
  final bool birth;

  /// Ids of recorded bleeds after [since] that nobody has called a period:
  /// they came in from a file. They stay in the records, but do not say that
  /// periods are back.
  final Set<String> notReturns;

  /// Whether [periods] show that cycles are back. The first bleeding after a
  /// birth or loss is not taken for a period until the person says so, and a
  /// file cannot say it for them.
  bool returnedIn(Iterable<CycleEvent> periods) => periods.any(
    (p) => p.startDate.isAfter(since) && !notReturns.contains(p.id),
  );
}

class PostpartumNotifier extends AsyncNotifier<PostpartumState?> {
  static const _sinceKey = 'cc.life.postpartum_since';
  static const _birthKey = 'cc.life.postpartum_birth';
  static const _notReturnsKey = 'cc.life.postpartum_not_returns.v1';

  @override
  Future<PostpartumState?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final since = DateTime.tryParse(prefs.getString(_sinceKey) ?? '');
    if (since == null) return null;
    return PostpartumState(
      since: since,
      // Unknown is treated as a loss: the quiet wording is right for both.
      birth: prefs.getBool(_birthKey) ?? false,
      notReturns: {...?prefs.getStringList(_notReturnsKey)},
    );
  }

  Future<void> begin(
    DateTime since, {
    required bool birth,
    Set<String> notReturns = const {},
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await _saveNotReturns(prefs, notReturns);
    await prefs.setBool(_birthKey, birth);
    await prefs.setString(_sinceKey, since.toIso8601String());
    state = AsyncData(
      PostpartumState(since: since, birth: birth, notReturns: notReturns),
    );
  }

  /// Recorded bleeds by id, [ids], that do not mean periods are back.
  Future<void> addNotReturns(Set<String> ids) => _changeNotReturns(
    (now) => {...now, ...ids},
  );

  /// Forgets [ids], which are no longer recorded.
  Future<void> removeNotReturns(Set<String> ids) => _changeNotReturns(
    (now) => now.difference(ids),
  );

  Future<void> _changeNotReturns(
    Set<String> Function(Set<String> now) change,
  ) async {
    final now = await future;
    if (now == null) return;
    final next = change(now.notReturns);
    if (next.length == now.notReturns.length) return;
    await _saveNotReturns(await SharedPreferences.getInstance(), next);
    state = AsyncData(
      PostpartumState(since: now.since, birth: now.birth, notReturns: next),
    );
  }

  static Future<void> _saveNotReturns(
    SharedPreferences prefs,
    Set<String> ids,
  ) => ids.isEmpty
      ? prefs.remove(_notReturnsKey)
      : prefs.setStringList(_notReturnsKey, ids.toList());

  Future<void> end() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sinceKey);
    await prefs.remove(_birthKey);
    await prefs.remove(_notReturnsKey);
    state = const AsyncData(null);
  }
}

/// What bleeding means right now, apart from the cycle records themselves.
enum BleedingContext { cycle, pregnant, postpartum }

/// Read by the tracker when bleeding is logged. It must not depend on the
/// tracker, which is why it is separate from [estimatePolicyProvider].
final bleedingContextProvider = FutureProvider<BleedingContext>((ref) async {
  final pregnancy = await ref.watch(pregnancyProvider.future);
  if (pregnancy.isActive) return BleedingContext.pregnant;
  final postpartum = await ref.watch(postpartumProvider.future);
  return postpartum == null
      ? BleedingContext.cycle
      : BleedingContext.postpartum;
});

/// The last span on hormonal contraception, noticed as the method changes.
/// The cycles in it are not natural cycles, and those after it settle slowly.
final hormoneSpanProvider =
    AsyncNotifierProvider<HormoneSpanNotifier, HormoneSpan?>(
      HormoneSpanNotifier.new,
    );

class HormoneSpan {
  const HormoneSpan({required this.from, this.until});
  final DateTime from;

  /// Null while still using it.
  final DateTime? until;
}

class HormoneSpanNotifier extends AsyncNotifier<HormoneSpan?> {
  static const fromKey = 'cc.life.hormones_from';
  static const untilKey = 'cc.life.hormones_until';

  @override
  Future<HormoneSpan?> build() async {
    // Reruns when the method changes; nothing here depends on the tracker.
    final hormonal = (await ref.watch(
          birthControlProvider.future,
        )).method.hormoneTag ==
        'Hormonal';
    final prefs = await SharedPreferences.getInstance();
    final today = ref.read(todayProvider);
    var from = DateTime.tryParse(prefs.getString(fromKey) ?? '');
    var until = DateTime.tryParse(prefs.getString(untilKey) ?? '');
    if (hormonal && (from == null || until != null)) {
      from = today;
      until = null;
      await prefs.setString(fromKey, from.toIso8601String());
      await prefs.remove(untilKey);
    } else if (!hormonal && from != null && until == null) {
      until = today;
      await prefs.setString(untilKey, until.toIso8601String());
    }
    return from == null ? null : HormoneSpan(from: from, until: until);
  }
}

/// How each day is marked, with the estimates the policy allows. Calendars
/// and week strips use this rather than [CycleTrackerState.statusFor].
final dayStatusProvider = Provider<DayStatus Function(DateTime day)>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  final policy = ref.watch(estimatePolicyProvider);
  return (day) =>
      tracker?.statusFor(day, policy: policy) ?? DayStatus.normal;
});

/// The one place that decides which estimates may be shown.
final estimatePolicyProvider = Provider<EstimatePolicy>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  final settings = ref.watch(appSettingsSyncProvider);
  final postpartum = ref.watch(postpartumProvider).valueOrNull;
  // A period recorded after the pregnancy ended means cycles are back.
  final returned =
      postpartum != null &&
      postpartum.returnedIn(tracker?.periods ?? const []);
  final method = ref.watch(birthControlProvider).valueOrNull?.method;
  return resolveEstimatePolicy(
    goal: tracker?.preferences.goal ?? TrackingGoal.trackPeriods,
    pregnancyActive: ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false,
    postpartum: postpartum != null && !returned,
    hormonalContraception: method?.hormoneTag == 'Hormonal',
    predictPeriods: settings.predictPeriods,
    showFertility: settings.showFertileWindow,
    firstPeriods: ref.watch(firstPeriodModeOnProvider),
    recordedPeriodStarts: tracker?.periods.length ?? 0,
  );
});
