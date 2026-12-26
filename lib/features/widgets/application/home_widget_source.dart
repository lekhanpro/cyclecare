import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../pet/application/companion_providers.dart';
import '../../pet/pet_provider.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../settings/application/app_lock_controller.dart';
import '../../system/application/look_controller.dart';
import '../../system/domain/companion_lines.dart';
import '../../system/domain/quick_log.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../domain/home_widget_snapshot.dart';
import 'home_widget_preferences.dart';

/// Why the widgets show nothing but the app's name.
enum WidgetsPrivate { appLock, discreetIcon, chosen }

/// Null while the choices are loading. A choice that cannot be read counts as
/// private, so an error never puts cycle words on a home screen.
final widgetsPrivateProvider = Provider<AsyncValue<WidgetsPrivate?>>((ref) {
  if (ref.watch(appLookProvider).discreet) {
    return const AsyncData(WidgetsPrivate.discreetIcon);
  }
  final lock = ref.watch(lockStatusProvider);
  final chosen = ref.watch(homeWidgetDiscreetProvider);
  final locked = lock.valueOrNull?.enabled ?? (lock.hasError ? true : null);
  final discreet = chosen.valueOrNull ?? (chosen.hasError ? true : null);
  if (locked == null || discreet == null) return const AsyncLoading();
  return AsyncData(
    locked
        ? WidgetsPrivate.appLock
        : discreet
        ? WidgetsPrivate.chosen
        : null,
  );
});

/// Everything a snapshot is made from. Listen to these to know when to make one.
final List<ProviderListenable<Object?>> homeWidgetSources = [
  cycleTrackerControllerProvider,
  appSettingsProvider,
  widgetsPrivateProvider,
  estimatePolicyProvider,
  pregnancyProvider,
  postpartumProvider,
  birthControlProvider,
  logFavouritesProvider,
  petProvider,
  todayProvider,
];

/// The snapshot from [today] on, or null while something it depends on is still
/// loading. [read] is `ref.read` or `ref.watch`.
HomeWidgetSnapshot? homeWidgetSnapshot(
  T Function<T>(ProviderListenable<T>) read, {
  required DateTime today,
  int days = kHomeWidgetDays,
}) {
  final tracker = read(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;

  final settingsAsync = read(appSettingsProvider);
  if (!settingsAsync.hasValue && !settingsAsync.hasError) return null;
  final settings = settingsAsync.valueOrNull ?? const AppSettings();

  final private = read(widgetsPrivateProvider);
  if (!private.hasValue) return null;

  // estimatePolicyProvider answers "cycling" while these are still loading; a
  // countdown pushed in that moment would stay on the home screen.
  if (!read(pregnancyProvider).hasValue ||
      !read(postpartumProvider).hasValue ||
      !read(birthControlProvider).hasValue) {
    return null;
  }

  // A companion that cannot be read is as good as hidden.
  final petAsync = read(petProvider);
  if (!petAsync.hasValue && !petAsync.hasError) return null;
  final pet = petAsync.valueOrNull;
  final loss = read(companionDayProvider)?.loss ?? true;

  return const HomeWidgetSnapshotBuilder().build(
    periods: tracker.periods,
    preferences: tracker.preferences,
    logs: tracker.logs,
    context: tracker.context,
    today: today,
    days: days,
    showFertileWindow: settings.showFertileWindow,
    showOvulation: settings.showOvulation,
    discreet: private.value != null,
    policy: read(estimatePolicyProvider),
    weekStart: settings.weekStart.weekday,
    quick: [
      if (tracker.preferences.onboardingCompleted)
        for (final pick in quickLogPicks(read(logFavouritesProvider)))
          HomeWidgetQuickItem(
            id: pick.id,
            label: pick.option.label,
            symbol: quickLogSymbol(pick)!,
          ),
    ],
    companion: pet == null || !pet.visible
        ? null
        : HomeWidgetCompanion(
            asset: pet.type.asset,
            name: pet.name,
            line: (date) =>
                pet.showsNotes ? companionLine(pet.name, date, loss: loss) : '',
          ),
  );
}
