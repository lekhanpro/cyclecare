import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home screen widget preferences
//
// One choice for now: discreet mode. When it is on, the widgets show only
// "CycleCare · Tap to open" — no countdown, phase or fertility words — for
// people whose home screen is seen by others. Turning on the app lock implies
// the same thing (see HomeWidgetSync); this switch is for people who want a
// quiet widget without a lock.
// ─────────────────────────────────────────────────────────────────────────────

class HomeWidgetDiscreetNotifier extends AsyncNotifier<bool> {
  static const storageKey = 'cc.home_widget.discreet';

  @override
  Future<bool> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(storageKey) ?? false;
  }

  /// Persists [value] first, so the widget never shows a choice that would be
  /// lost on restart. Throws [StateError] when storage refuses.
  Future<void> setDiscreet(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(storageKey, value)) {
      throw StateError('Could not save the widget privacy choice.');
    }
    state = AsyncData(value);
  }
}

final homeWidgetDiscreetProvider =
    AsyncNotifierProvider<HomeWidgetDiscreetNotifier, bool>(
  HomeWidgetDiscreetNotifier.new,
);
