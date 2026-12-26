import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../health/application/health_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import 'cycle_tracker_controller.dart';

/// Storage keys for how the Log is shown. Backup and erase use this list.
abstract final class LogPreferenceKeys {
  /// Options pinned to the top of the Log, as `fieldId|label`.
  static const favourites = 'cc.log.favourites.v1';

  /// Whether the private sections are hidden.
  static const hidePrivate = 'cc.log.hide_private.v1';

  /// Whether it was explained that a symptom can say how strong it was.
  static const strengthTaught = 'cc.log.strength_taught.v1';

  static const all = [favourites, hidePrivate, strengthTaught];
}

/// Options the person pinned, in the order they pinned them.
class LogFavouritesNotifier extends Notifier<List<LogPick>> {
  late Future<void> _ready;

  @override
  List<LogPick> build() {
    _ready = _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = [
      for (final id
          in prefs.getStringList(LogPreferenceKeys.favourites) ??
              const <String>[])
        ?LogPick.tryParse(id),
    ];
  }

  Future<void> toggle(LogPick pick) async {
    await _ready;
    final next = state.contains(pick)
        ? [
            for (final other in state)
              if (other != pick) other,
          ]
        : [...state, pick];
    final prefs = await SharedPreferences.getInstance();
    if (await prefs.setStringList(LogPreferenceKeys.favourites, [
      for (final pick in next) pick.id,
    ])) {
      state = next;
    }
  }
}

final logFavouritesProvider =
    NotifierProvider<LogFavouritesNotifier, List<LogPick>>(
      LogFavouritesNotifier.new,
    );

/// Whether the private sections are hidden. Remembered, so opening the app
/// next to someone never undoes the choice.
class LogPrivacyNotifier extends Notifier<bool> {
  late Future<void> _ready;

  @override
  bool build() {
    _ready = _load();
    return false;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(LogPreferenceKeys.hidePrivate) ?? false;
  }

  Future<void> set(bool hidden) async {
    await _ready;
    state = hidden;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(LogPreferenceKeys.hidePrivate, hidden);
  }
}

final logPrivacyProvider = NotifierProvider<LogPrivacyNotifier, bool>(
  LogPrivacyNotifier.new,
);

/// Whether the one hint about how strong a symptom was has been shown.
class LogStrengthTaughtNotifier extends Notifier<bool> {
  @override
  bool build() {
    unawaited(_load());
    // Until this is known, nothing is explained twice.
    return true;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(LogPreferenceKeys.strengthTaught) ?? false;
  }

  Future<void> done() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(LogPreferenceKeys.strengthTaught, true);
  }
}

final logStrengthTaughtProvider =
    NotifierProvider<LogStrengthTaughtNotifier, bool>(
      LogStrengthTaughtNotifier.new,
    );

/// The groups in the order this person's goal and conditions suggest. Their
/// own order, when they set one, still wins.
final suggestedLogGroupsProvider = Provider<List<LogGroup>>(
  (ref) => suggestedLogGroups(
    goal:
        ref.watch(
          cycleTrackerControllerProvider.select(
            (tracker) => tracker.valueOrNull?.preferences.goal,
          ),
        ) ??
        TrackingGoal.trackPeriods,
    conditionFields: ref.watch(conditionSuggestionsProvider).logFields,
  ),
);
