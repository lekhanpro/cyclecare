import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../birth_control/application/birth_control_controller.dart';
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
  const PostpartumState({required this.since, required this.birth});

  final DateTime since;

  /// False after a loss. Nothing about a baby may be shown then.
  final bool birth;
}

class PostpartumNotifier extends AsyncNotifier<PostpartumState?> {
  static const _sinceKey = 'cc.life.postpartum_since';
  static const _birthKey = 'cc.life.postpartum_birth';

  @override
  Future<PostpartumState?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final since = DateTime.tryParse(prefs.getString(_sinceKey) ?? '');
    if (since == null) return null;
    return PostpartumState(
      since: since,
      // Unknown is treated as a loss: the quiet wording is right for both.
      birth: prefs.getBool(_birthKey) ?? false,
    );
  }

  Future<void> begin(DateTime since, {required bool birth}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_birthKey, birth);
    await prefs.setString(_sinceKey, since.toIso8601String());
    state = AsyncData(PostpartumState(since: since, birth: birth));
  }

  Future<void> end() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sinceKey);
    await prefs.remove(_birthKey);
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
      (tracker?.periods.any((p) => p.startDate.isAfter(postpartum.since)) ??
          false);
  final method = ref.watch(birthControlProvider).valueOrNull?.method;
  return resolveEstimatePolicy(
    goal: tracker?.preferences.goal ?? TrackingGoal.trackPeriods,
    pregnancyActive: ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false,
    postpartum: postpartum != null && !returned,
    hormonalContraception: method?.hormoneTag == 'Hormonal',
    predictPeriods: settings.predictPeriods,
    showFertility: settings.showFertileWindow,
  );
});
