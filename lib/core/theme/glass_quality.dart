import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming, ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Glass quality
//
// Which kind of glass this phone draws. One decision, made here; a surface asks
// `GlassPreferences.tierOf(context)` and never looks at the backend itself.
//
//   Reduce Transparency or high contrast   always solid
//   --dart-define=GLASS=solid|painted|frosted|refractive   for testing
//   the person's own choice                cc.glass_quality
//   automatic                              refractive where the renderer can,
//                                          stepping down when frames are slow
//
// Automatic only ever steps down while the app is open: a material that changes
// back and forth is worse than a plainer one.
// ─────────────────────────────────────────────────────────────────────────────

/// How a floating surface is drawn, plainest first.
enum GlassTier {
  /// Opaque fill and a hairline. No blur anywhere.
  solid,

  /// A heavier translucent fill and a lit rim, reading nothing behind it.
  painted,

  /// Blur behind a lit rim. Works on every renderer.
  frosted,

  /// Refraction at the edge as well. Needs shader image filters (Impeller).
  refractive,
}

/// The person's choice in Settings. Stored by [name].
enum GlassQuality {
  auto('Auto', 'The best glass your phone draws smoothly.'),
  clear('Clear', 'Bars and sheets bend what is behind them.'),
  frosted('Frosted', 'Bars and sheets blur what is behind them.'),
  simple('Simple', 'Painted glass. The lightest on the battery.');

  const GlassQuality(this.label, this.description);

  final String label;
  final String description;
}

/// Automatic starts at refractive where the renderer supports it.
///
/// Set to false to start at frosted instead, which leaves refraction to people
/// who choose Clear. See "Glass checks" in DESIGN.md.
const bool kRefractiveByDefault = true;

/// The state behind the tier: the choice and what this phone has shown it can
/// draw.
@immutable
class GlassQualityState {
  const GlassQualityState({
    this.choice = GlassQuality.auto,
    this.measured = GlassTier.refractive,
  });

  final GlassQuality choice;

  /// The best tier that has not been found too slow here.
  final GlassTier measured;

  static const String _define = String.fromEnvironment('GLASS');

  /// The tier forced by `--dart-define=GLASS=`, if any.
  static final GlassTier? forced = GlassTier.values
      .where((tier) => tier.name == _define)
      .firstOrNull;

  GlassTier get tier => resolve(
    choice: choice,
    measured: measured,
    canRefract: ImageFilter.isShaderFilterSupported,
    forced: forced,
  );

  /// The whole policy, apart from accessibility, as a pure function.
  static GlassTier resolve({
    required GlassQuality choice,
    required GlassTier measured,
    required bool canRefract,
    GlassTier? forced,
  }) {
    final wanted =
        forced ??
        switch (choice) {
          GlassQuality.simple => GlassTier.painted,
          GlassQuality.frosted => GlassTier.frosted,
          GlassQuality.clear => GlassTier.refractive,
          GlassQuality.auto =>
            kRefractiveByDefault || measured.index < GlassTier.frosted.index
                ? measured
                : GlassTier.frosted,
        };
    return wanted == GlassTier.refractive && !canRefract
        ? GlassTier.frosted
        : wanted;
  }

  GlassQualityState copyWith({GlassQuality? choice, GlassTier? measured}) =>
      GlassQualityState(
        choice: choice ?? this.choice,
        measured: measured ?? this.measured,
      );
}

/// Reads and saves the choice, and steps down when real frames are slow.
class GlassQualityNotifier extends Notifier<GlassQualityState> {
  static const String choiceKey = 'cc.glass_quality';
  static const String measuredKey = 'cc.glass_measured';

  /// Raise this when the glass gets cheaper or dearer to draw, so a phone's old
  /// result is measured again.
  static const int _engine = 3;

  /// A result is kept this long. A phone that was hot or saving power on the
  /// day it was measured gets another chance.
  static const Duration _keepFor = Duration(days: 30);

  FrameBudget? _budget;
  bool _disposed = false;

  @override
  GlassQualityState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _stopMeasuring();
    });
    unawaited(_load());
    return const GlassQualityState();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    final choice = GlassQuality.values
        .where((q) => q.name == prefs.getString(choiceKey))
        .firstOrNull;
    state = state.copyWith(
      choice: choice,
      measured: decodeMeasured(prefs.getString(measuredKey), DateTime.now()),
    );
    _measure();
  }

  /// Saves the person's choice.
  Future<void> choose(GlassQuality choice) async {
    state = state.copyWith(choice: choice);
    _measure();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(choiceKey, choice.name);
  }

  void _measure() {
    _stopMeasuring();
    // Debug frames say nothing about the phone, and a forced or chosen tier is
    // not ours to change.
    if (kDebugMode ||
        GlassQualityState.forced != null ||
        state.choice != GlassQuality.auto ||
        state.tier.index <= GlassTier.painted.index) {
      return;
    }
    final rate =
        WidgetsBinding
            .instance
            .platformDispatcher
            .views
            .firstOrNull
            ?.display
            .refreshRate ??
        60;
    _budget = FrameBudget(refreshRate: rate);
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void _stopMeasuring() {
    if (_budget == null) return;
    _budget = null;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    final budget = _budget;
    if (budget == null) return;
    for (final timing in timings) {
      if (!budget.add(timing.rasterDuration)) continue;
      // Straight to painted: frost costs the same read of the page as the lens.
      const lower = GlassTier.painted;
      state = state.copyWith(measured: lower);
      unawaited(_remember(lower));
      _measure();
      return;
    }
  }

  Future<void> _remember(GlassTier tier) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(measuredKey, encodeMeasured(tier, DateTime.now()));
  }

  @visibleForTesting
  static String encodeMeasured(GlassTier tier, DateTime at) =>
      '$_engine|${tier.name}|${at.millisecondsSinceEpoch}';

  @visibleForTesting
  static GlassTier decodeMeasured(String? stored, DateTime now) {
    final parts = stored?.split('|') ?? const <String>[];
    if (parts.length != 3 || parts[0] != '$_engine') {
      return GlassTier.refractive;
    }
    final at = int.tryParse(parts[2]);
    final tier = GlassTier.values.where((t) => t.name == parts[1]).firstOrNull;
    if (at == null || tier == null) return GlassTier.refractive;
    final age = now.difference(DateTime.fromMillisecondsSinceEpoch(at));
    return age > _keepFor ? GlassTier.refractive : tier;
  }
}

/// Decides from raster times whether this phone keeps up.
///
/// It looks at windows of [windowSize] frames and says "too slow" after two
/// slow windows running, so one heavy screen or a pause for a shader does not
/// change how the app looks. A window at more than twice the limit is enough on
/// its own: a phone that far behind should not have to stutter through another.
class FrameBudget {
  FrameBudget({required double refreshRate})
    : limit = Duration(
        microseconds: math.max(
          (1e6 / refreshRate.clamp(30, 240) * 0.95).round(),
          15800,
        ),
      );

  static const int windowSize = 60;

  /// Frames skipped first: the opening frames compile shaders and load images.
  static const int warmUp = 30;

  /// Four frames in five have to be at least this quick. Never less than a 60 Hz
  /// frame: judged against 8 ms, a fast screen turned the glass into paint on
  /// phones that were drawing it smoothly.
  final Duration limit;

  int _seen = 0;
  int _slowWindows = 0;
  final List<int> _window = <int>[];

  /// Adds one frame. True when the current tier should be given up.
  bool add(Duration raster) {
    if (_seen++ < warmUp) return false;
    _window.add(raster.inMicroseconds);
    if (_window.length < windowSize) return false;
    _window.sort();
    final p80 = _window[(windowSize * 0.8).floor()];
    _window.clear();
    if (p80 > limit.inMicroseconds * 2) return true;
    _slowWindows = p80 > limit.inMicroseconds ? _slowWindows + 1 : 0;
    return _slowWindows >= 2;
  }
}

/// The app's glass quality. Settings reads `.choice` and calls
/// `ref.read(glassQualityProvider.notifier).choose(...)`.
final glassQualityProvider =
    NotifierProvider<GlassQualityNotifier, GlassQualityState>(
      GlassQualityNotifier.new,
    );
