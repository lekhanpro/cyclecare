import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/haptics.dart';
import '../theme/app_colors.dart';
import '../utils/units.dart';

// ─────────────────────────────────────────────────────────────────────────────
// App-wide presentation settings: palette, theme mode, privacy, haptics,
// week start, and which cycle overlays the calendar draws.
// ─────────────────────────────────────────────────────────────────────────────

/// Which day a calendar week begins on. Stored as [DateTime]'s weekday
/// numbering so it can be used in date math without translation.
enum WeekStart {
  monday(DateTime.monday, 'Monday'),
  saturday(DateTime.saturday, 'Saturday'),
  sunday(DateTime.sunday, 'Sunday');

  const WeekStart(this.weekday, this.label);

  final int weekday;
  final String label;
}

/// How CycleCare resolves app-authored motion.
///
/// [system] follows the platform accessibility setting. [play] is an explicit
/// opt-in to app motion, while [pause] removes decorative movement regardless
/// of the platform setting.
enum AppMotionPreference {
  system,
  play,
  pause;

  String get label => switch (this) {
        AppMotionPreference.system => 'System',
        AppMotionPreference.play => 'Play',
        AppMotionPreference.pause => 'Pause',
      };
}

class AppSettings {
  const AppSettings({
    this.palette = AppPalette.pinkRose,
    this.themeMode = ThemeMode.system,
    this.motionPreference = AppMotionPreference.system,
    this.privacyMode = false,
    this.hapticsEnabled = true,
    this.weekStart = WeekStart.monday,
    this.showFertileWindow = true,
    this.showOvulation = true,
    this.reduceTransparency = false,
    this.hydrationGoalMl,
    this.showDeviationNotices = true,
    this.predictPeriods = true,
    this.units = const Units(),
  });

  /// Smallest and largest daily water goal a person can set, in millilitres.
  static const int minHydrationGoalMl = 250;
  static const int maxHydrationGoalMl = 6000;

  /// Whether [value] is an acceptable [hydrationGoalMl].
  static bool isValidHydrationGoal(int value) =>
      value >= minHydrationGoalMl && value <= maxHydrationGoalMl;

  final AppPalette palette;
  final ThemeMode themeMode;
  final AppMotionPreference motionPreference;
  final bool privacyMode;
  final bool hapticsEnabled;
  final WeekStart weekStart;
  final bool showFertileWindow;
  final bool showOvulation;

  /// App-level request for solid surfaces instead of translucent glass. The
  /// platform's own accessibility request is honoured separately; this lets a
  /// person ask for it inside CycleCare alone.
  final bool reduceTransparency;

  /// Optional daily water goal in millilitres. Null means no goal has been
  /// set, in which case the app shows the amount logged and makes no
  /// percentage or "goal reached" claim.
  final int? hydrationGoalMl;

  /// Whether cycle-deviation notices (irregular, infrequent, prolonged,
  /// spotting) may be shown. Turning this off hides the notices only; no
  /// record is changed.
  final bool showDeviationNotices;

  /// Whether future periods are estimated at all. Off suits long or absent
  /// cycles, where a monthly guess is only noise.
  final bool predictPeriods;

  /// How temperature, weight and water are shown and typed. Records stay in
  /// Celsius, kilograms and millilitres whatever is chosen here.
  final Units units;

  /// Retained so existing callers keep compiling. Prefer [themeMode] — it
  /// distinguishes "follow the system" from an explicit light choice, which
  /// a plain boolean cannot.
  bool get isDark => themeMode == ThemeMode.dark;

  AppSettings copyWith({
    AppPalette? palette,
    ThemeMode? themeMode,
    AppMotionPreference? motionPreference,
    bool? privacyMode,
    bool? hapticsEnabled,
    WeekStart? weekStart,
    bool? showFertileWindow,
    bool? showOvulation,
    bool? reduceTransparency,
    Object? hydrationGoalMl = _unset,
    bool? showDeviationNotices,
    bool? predictPeriods,
    Units? units,
  }) =>
      AppSettings(
        palette: palette ?? this.palette,
        themeMode: themeMode ?? this.themeMode,
        motionPreference: motionPreference ?? this.motionPreference,
        privacyMode: privacyMode ?? this.privacyMode,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        weekStart: weekStart ?? this.weekStart,
        showFertileWindow: showFertileWindow ?? this.showFertileWindow,
        showOvulation: showOvulation ?? this.showOvulation,
        reduceTransparency: reduceTransparency ?? this.reduceTransparency,
        // Sentinel rather than null-coalescing so the goal can be cleared
        // back to "no goal", which `hydrationGoalMl: null` alone cannot say.
        hydrationGoalMl: identical(hydrationGoalMl, _unset)
            ? this.hydrationGoalMl
            : hydrationGoalMl as int?,
        showDeviationNotices: showDeviationNotices ?? this.showDeviationNotices,
        predictPeriods: predictPeriods ?? this.predictPeriods,
        units: units ?? this.units,
      );

  static const Object _unset = Object();
}

class AppSettingsNotifier extends AsyncNotifier<AppSettings> {
  static const _paletteKey = 'cc.palette';
  static const _darkKey = 'cc.dark';
  static const _themeModeKey = 'cc.theme_mode';
  static const _motionPreferenceKey = 'cc.motion';
  static const _privacyKey = 'cc.privacy';
  static const _hapticsKey = 'cc.haptics';
  static const _weekStartKey = 'cc.week_start';
  static const _showFertileKey = 'cc.show_fertile';
  static const _showOvulationKey = 'cc.show_ovulation';
  static const _reduceTransparencyKey = 'cc.reduce_transparency';
  static const _hydrationGoalKey = 'cc.hydration_goal_ml';
  static const _deviationNoticesKey = 'cc.deviation_notices';
  static const _predictPeriodsKey = 'cc.predict_periods';
  static const _temperatureUnitKey = 'cc.unit.temperature';
  static const _weightUnitKey = 'cc.unit.weight';
  static const _volumeUnitKey = 'cc.unit.volume';

  @override
  Future<AppSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final settings = AppSettings(
      palette: AppPalette.values[
          (prefs.getInt(_paletteKey) ?? 0).clamp(0, AppPalette.values.length - 1)],
      themeMode: _readThemeMode(prefs),
      motionPreference: AppMotionPreference.values[
          (prefs.getInt(_motionPreferenceKey) ?? 0)
              .clamp(0, AppMotionPreference.values.length - 1)],
      privacyMode: prefs.getBool(_privacyKey) ?? false,
      hapticsEnabled: prefs.getBool(_hapticsKey) ?? true,
      weekStart: WeekStart.values[
          (prefs.getInt(_weekStartKey) ?? 0).clamp(0, WeekStart.values.length - 1)],
      showFertileWindow: prefs.getBool(_showFertileKey) ?? true,
      showOvulation: prefs.getBool(_showOvulationKey) ?? true,
      reduceTransparency: prefs.getBool(_reduceTransparencyKey) ?? false,
      hydrationGoalMl: _readHydrationGoal(prefs),
      showDeviationNotices: prefs.getBool(_deviationNoticesKey) ?? true,
      predictPeriods: prefs.getBool(_predictPeriodsKey) ?? true,
      units: Units(
        temperature: _named(
          TemperatureUnit.values,
          prefs.getString(_temperatureUnitKey),
        ),
        weight: _named(WeightUnit.values, prefs.getString(_weightUnitKey)),
        volume: _named(VolumeUnit.values, prefs.getString(_volumeUnitKey)),
      ),
    );
    Haptics.enabled = settings.hapticsEnabled;
    return settings;
  }

  /// Reads the tri-state theme mode, falling back to the legacy boolean so
  /// users who set dark mode in an earlier build keep it after upgrading.
  ThemeMode _readThemeMode(SharedPreferences prefs) {
    final stored = prefs.getInt(_themeModeKey);
    if (stored != null) {
      return ThemeMode.values[stored.clamp(0, ThemeMode.values.length - 1)];
    }
    final legacyDark = prefs.getBool(_darkKey);
    if (legacyDark == true) return ThemeMode.dark;
    if (legacyDark == false) return ThemeMode.light;
    return ThemeMode.system;
  }

  /// A stored goal outside the accepted range is read as "no goal" rather than
  /// clamped: a clamped value would be a goal the person never chose.
  int? _readHydrationGoal(SharedPreferences prefs) {
    final Object? stored = prefs.get(_hydrationGoalKey);
    if (stored is! int || !AppSettings.isValidHydrationGoal(stored)) {
      return null;
    }
    return stored;
  }

  /// Stored by name; anything unknown reads as the first, metric, value.
  static T _named<T extends Enum>(List<T> values, String? name) =>
      values.firstWhere((v) => v.name == name, orElse: () => values.first);

  AppSettings get _current => state.valueOrNull ?? const AppSettings();

  Future<void> _persist(
    AppSettings next,
    Future<bool> Function(SharedPreferences prefs) write,
  ) async {
    final previous = _current;
    state = AsyncData(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await write(prefs);
      if (!saved) {
        throw StateError('CycleCare could not save this setting.');
      }
    } catch (error, stackTrace) {
      // Do not roll an older failed write over a newer choice that has already
      // replaced it while the platform call was pending.
      if (identical(state.valueOrNull, next)) {
        state = AsyncData(previous);
        Haptics.enabled = previous.hapticsEnabled;
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> setPalette(AppPalette palette) => _persist(
        _current.copyWith(palette: palette),
        (prefs) => prefs.setInt(_paletteKey, palette.index),
      );

  Future<void> setThemeMode(ThemeMode mode) => _persist(
        _current.copyWith(themeMode: mode),
        (prefs) => prefs.setInt(_themeModeKey, mode.index),
      );

  Future<void> setMotionPreference(AppMotionPreference preference) => _persist(
        _current.copyWith(motionPreference: preference),
        (prefs) => prefs.setInt(_motionPreferenceKey, preference.index),
      );

  Future<void> setPrivacy(bool value) => _persist(
        _current.copyWith(privacyMode: value),
        (prefs) => prefs.setBool(_privacyKey, value),
      );

  Future<void> setHaptics(bool value) {
    Haptics.enabled = value;
    return _persist(
      _current.copyWith(hapticsEnabled: value),
      (prefs) => prefs.setBool(_hapticsKey, value),
    );
  }

  Future<void> setWeekStart(WeekStart value) => _persist(
        _current.copyWith(weekStart: value),
        (prefs) => prefs.setInt(_weekStartKey, value.index),
      );

  Future<void> setShowFertileWindow(bool value) => _persist(
        _current.copyWith(showFertileWindow: value),
        (prefs) => prefs.setBool(_showFertileKey, value),
      );

  Future<void> setShowOvulation(bool value) => _persist(
        _current.copyWith(showOvulation: value),
        (prefs) => prefs.setBool(_showOvulationKey, value),
      );

  Future<void> setReduceTransparency(bool value) => _persist(
        _current.copyWith(reduceTransparency: value),
        (prefs) => prefs.setBool(_reduceTransparencyKey, value),
      );

  /// Sets the daily water goal, or clears it with `null`.
  ///
  /// Completes with an [ArgumentError] for a value outside
  /// [AppSettings.minHydrationGoalMl]..[AppSettings.maxHydrationGoalMl]; an
  /// out-of-range goal is never stored or silently adjusted, and the current
  /// state is left unchanged.
  Future<void> setHydrationGoalMl(int? value) async {
    if (value != null && !AppSettings.isValidHydrationGoal(value)) {
      throw ArgumentError.value(
        value,
        'value',
        'must be between ${AppSettings.minHydrationGoalMl} and '
            '${AppSettings.maxHydrationGoalMl} ml',
      );
    }
    await _persist(
      _current.copyWith(hydrationGoalMl: value),
      (prefs) => value == null
          ? prefs.remove(_hydrationGoalKey)
          : prefs.setInt(_hydrationGoalKey, value),
    );
  }

  Future<void> setPredictPeriods(bool value) => _persist(
        _current.copyWith(predictPeriods: value),
        (prefs) => prefs.setBool(_predictPeriodsKey, value),
      );

  Future<void> setTemperatureUnit(TemperatureUnit value) => _persist(
        _current.copyWith(
          units: Units(
            temperature: value,
            weight: _current.units.weight,
            volume: _current.units.volume,
          ),
        ),
        (prefs) => prefs.setString(_temperatureUnitKey, value.name),
      );

  Future<void> setWeightUnit(WeightUnit value) => _persist(
        _current.copyWith(
          units: Units(
            temperature: _current.units.temperature,
            weight: value,
            volume: _current.units.volume,
          ),
        ),
        (prefs) => prefs.setString(_weightUnitKey, value.name),
      );

  Future<void> setVolumeUnit(VolumeUnit value) => _persist(
        _current.copyWith(
          units: Units(
            temperature: _current.units.temperature,
            weight: _current.units.weight,
            volume: value,
          ),
        ),
        (prefs) => prefs.setString(_volumeUnitKey, value.name),
      );

  Future<void> setShowDeviationNotices(bool value) => _persist(
        _current.copyWith(showDeviationNotices: value),
        (prefs) => prefs.setBool(_deviationNoticesKey, value),
      );
}

final appSettingsProvider =
    AsyncNotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

// Convenience sync accessor — returns default while loading
extension AppSettingsX on AsyncValue<AppSettings> {
  AppSettings get settings => valueOrNull ?? const AppSettings();
}

// Sync provider that always returns a value (uses default while loading)
final appSettingsSyncProvider = Provider<AppSettings>((ref) {
  return ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
});
