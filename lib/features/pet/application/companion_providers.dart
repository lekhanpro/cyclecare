import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/companion_day.dart';
import '../domain/companion_notes.dart';
import '../domain/companion_record.dart';
import '../domain/garden.dart';
import '../pet_provider.dart';

/// Today as the companion sees it. Null until the records are loaded.
final companionDayProvider = Provider<CompanionDay?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  final policy = ref.watch(estimatePolicyProvider);
  final postpartum = ref.watch(postpartumProvider).valueOrNull;
  final (privacy, ovulation) = ref.watch(
    appSettingsSyncProvider.select((s) => (s.privacyMode, s.showOvulation)),
  );
  return CompanionDay.from(
    tracker,
    today: ref.watch(todayProvider),
    policy: policy,
    loss:
        policy.stage == LifeStage.postpartum &&
        postpartum != null &&
        !postpartum.birth,
    privacyMode: privacy,
    showOvulation: ovulation,
  );
});

final companionNoteProvider = Provider<CompanionNote?>((ref) {
  final day = ref.watch(companionDayProvider);
  final state = ref.watch(petProvider).valueOrNull;
  return day == null || state == null ? null : buildNote(day, state);
});

/// Every bed, newest first.
final gardenProvider = Provider<List<GardenBed>>((ref) {
  final day = ref.watch(companionDayProvider);
  return day == null ? const [] : buildGarden(day);
});

/// Goes up by one each time something the companion can see is recorded. A
/// scene compares it with the last one it answered, so a record saved on
/// another tab is greeted once, when the companion is next in view.
final savedRecordProvider = NotifierProvider<SavedRecordNotifier, int>(
  SavedRecordNotifier.new,
);

class SavedRecordNotifier extends Notifier<int> {
  @override
  int build() {
    ref.listen(cycleTrackerControllerProvider, (before, after) {
      final was = before?.valueOrNull;
      final now = after.valueOrNull;
      if (was == null || now == null || identical(was.logs, now.logs)) return;
      final today = ref.read(todayProvider);
      final record = CompanionRecord.from(now.logFor(today));
      final changedToday =
          record != null &&
          record.signature !=
              CompanionRecord.from(was.logFor(today))?.signature;
      if (changedToday || _count(now) > _count(was)) state++;
    });
    return 0;
  }

  static int _count(CycleTrackerState tracker) =>
      tracker.logs.where((log) => CompanionRecord.from(log) != null).length;
}
