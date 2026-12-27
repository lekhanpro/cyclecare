import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/system_appearance_sync.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../self_care/domain/breathing_pattern.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../application/companion_providers.dart';
import '../domain/sky.dart';
import '../pet_models.dart';
import '../pet_provider.dart';
import 'garden_scene.dart';
import 'pet_actor.dart';
import 'pet_controller.dart';
import 'scene_palette.dart';

/// A session this long counts as a moment.
const Duration breathCounts = Duration(seconds: 30);

/// How full the lungs are at [position]: 0 empty, 1 full.
double breathLevel(BreathPosition position) {
  final eased = Curves.easeInOutSine.transform(position.stepProgress);
  return switch (position.step.phase) {
    BreathPhase.inhale => eased,
    BreathPhase.holdIn => 1,
    BreathPhase.exhale => 1 - eased,
    BreathPhase.holdOut => 0,
  };
}

/// Breathing together, full screen.
///
/// The companion, the ring, the words and the count all come from one elapsed
/// time, which is the companion's own clock. It stops when the app is put
/// away, so coming back carries on from the same breath.
class BreatheScreen extends ConsumerStatefulWidget {
  const BreatheScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push(
        PageRouteBuilder<void>(
          transitionDuration: Motion.of(context)(AppDurations.modal),
          reverseTransitionDuration: Motion.of(context)(AppDurations.exit),
          pageBuilder: (_, _, _) => const BreatheScreen(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );

  @override
  ConsumerState<BreatheScreen> createState() => _BreatheScreenState();
}

enum _Stage { ready, breathing, done }

class _BreatheScreenState extends ConsumerState<BreatheScreen> {
  static const _pattern = BreathingPattern.calm;
  static const _lengths = [1, 3, 5];

  final _pet = PetController();

  /// Which breath step, and the count within it. Rebuilds the words once a
  /// second, never the scene.
  final _beat = ValueNotifier<(BreathPhase, int)>((BreathPhase.inhale, 4));

  _Stage _stage = _Stage.ready;
  int _minutes = 1;
  Duration _elapsed = Duration.zero;
  bool _finished = false;
  bool _still = false;
  Timer? _steps;
  final Set<String> _noted = {};

  Duration get _session =>
      _pattern.totalFor(_pattern.cyclesFor(Duration(minutes: _minutes)));

  @override
  void initState() {
    super.initState();
    _pet.onTick = (dt) {
      if (_stage == _Stage.breathing) {
        _advance(Duration(microseconds: (dt * 1e6).round()));
      }
    };
  }

  @override
  void dispose() {
    _steps?.cancel();
    _pet.dispose();
    _beat.dispose();
    super.dispose();
  }

  void _start() {
    Haptics.commit();
    setState(() {
      _stage = _Stage.breathing;
      _elapsed = Duration.zero;
    });
    _advance(Duration.zero);
    if (_still) {
      // Without motion the clock is a step a second: the words lead.
      _steps = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _advance(const Duration(seconds: 1)),
      );
    }
  }

  void _advance(Duration by) {
    _elapsed += by;
    if (_elapsed >= _session) {
      _stop(finished: true);
      return;
    }
    final at = _pattern.positionAt(_elapsed);
    _pet.breath = breathLevel(at);
    if (_still) _pet.settle(.4);
    final beat = (at.step.phase, at.countdown);
    if (beat.$1 != _beat.value.$1 && _elapsed > Duration.zero) {
      Haptics.selection();
    }
    _beat.value = beat;
  }

  void _stop({bool finished = false}) {
    _steps?.cancel();
    _pet.breath = null;
    if (_elapsed >= breathCounts) {
      unawaited(
        ref.read(petProvider.notifier).breathed().catchError((Object _) {}),
      );
    }
    if (_still) _pet.relax();
    setState(() {
      _stage = _Stage.done;
      _finished = finished;
    });
  }

  Future<void> _note(String mood) async {
    if (!_noted.add(mood)) return;
    setState(() {});
    try {
      await ref
          .read(cycleTrackerControllerProvider.notifier)
          .patchLog(
            ref.read(todayProvider),
            (latest) =>
                latest.moods.contains(mood) ||
                    latest.moods.length >= DailyLog.maxMoods
                ? latest
                : latest.copyWith(moods: [...latest.moods, mood]),
          );
      if (mounted) showAppToast(context, message: 'Saved to today.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _noted.remove(mood));
      showAppToast(
        context,
        message: 'Could not save. Please try again.',
        kind: ToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petProvider).valueOrNull ?? const CompanionState();
    final day = ref.watch(companionDayProvider);
    _still = companionHoldsStill(context, state.motion);
    final band = SkyBand.at(ref.read(clockProvider)());
    final palette = ScenePalette.of(
      band,
      dark: context.isDark,
      gentle: day?.gentle ?? false,
    );
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemAppearanceSync.styleFor(dark: palette.isDark),
      child: Scaffold(
        backgroundColor: palette.ground,
        body: Stack(
          children: [
            Positioned.fill(
              child: GardenScene(
                type: state.type,
                controller: _pet,
                band: band,
                still: _still,
                gentle: day?.gentle ?? false,
                horizon: .50,
                petFoot: large ? .50 : .68,
                petShare: large ? .40 : .60,
                rounded: false,
                touchable: _stage != _Stage.breathing,
                behindPet: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _RingPainter(
                        controller: _pet,
                        level: () => _stage == _Stage.breathing
                            ? breathLevel(_pattern.positionAt(_elapsed))
                            : .35,
                        active: _stage == _Stage.breathing,
                        still: _still,
                        centre: large ? .40 : .51,
                        dark: palette.isDark,
                      ),
                    ),
                  ),
                ),
                semanticLabel: '${state.name}, breathing with you.',
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.md,
                        0,
                      ),
                      child: GlassIconButton(
                        key: const ValueKey('breathe-close'),
                        icon: AppIcons.close,
                        semanticLabel: 'Close',
                        onTap: () {
                          if (_stage == _Stage.breathing) _stop();
                          Navigator.pop(context);
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxl,
                    ),
                    // Large already: it grows a little more, not twice.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: _words(palette, state.name),
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    flex: large ? 6 : 0,
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: _controls(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _words(ScenePalette palette, String name) {
    final big = AppTextStyles.heading(
      fontSize: 34,
    ).copyWith(fontFamily: AppFonts.serif, color: palette.ink);
    return switch (_stage) {
      _Stage.ready => Text(
        'Breathe with $name',
        textAlign: TextAlign.center,
        style: big,
      ),
      _Stage.breathing => ValueListenableBuilder(
        valueListenable: _beat,
        builder: (context, beat, _) => Column(
          children: [
            // The change of breath is spoken. The count is only for the eyes.
            Semantics(
              liveRegion: true,
              child: Text(
                beat.$1.label,
                textAlign: TextAlign.center,
                style: big,
              ),
            ),
            ExcludeSemantics(
              child: Text(
                '${beat.$2}',
                style: AppTextStyles.title1.copyWith(
                  color: palette.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
      _Stage.done => Semantics(
        liveRegion: true,
        child: Text(
          _finished ? 'Notice how you feel.' : 'That was enough.',
          textAlign: TextAlign.center,
          style: big,
        ),
      ),
    };
  }

  Widget _controls() => switch (_stage) {
    _Stage.breathing => GlassButton(
      key: const ValueKey('breathe-end'),
      label: 'End',
      kind: GlassButtonKind.glass,
      expand: true,
      onPressed: _stop,
    ),
    _Stage.ready => _Card(
      children: [
        SegmentedTabs<int>(
          semanticLabel: 'Length',
          segments: [
            for (final m in _lengths) SegmentOption(value: m, label: '$m min'),
          ],
          value: _minutes,
          onChanged: (m) => setState(() => _minutes = m),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          key: const ValueKey('breathe-start'),
          label: 'Start',
          expand: true,
          onPressed: _start,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'In for 4, out for 6. For relaxation only. $breathingSafetyNote',
          textAlign: TextAlign.center,
          style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
        ),
      ],
    ),
    _Stage.done => _Card(
      children: [
        Text(
          'Add a mood to today, if you like.',
          style: AppTextStyles.subheadline.copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        ChoiceChipGroup<String>(
          semanticLabel: 'Mood',
          choices: const [
            Choice('Calm', 'Calm'),
            Choice('Happy', 'Happy'),
            Choice('Anxious', 'Anxious'),
            Choice('Stressed', 'Stressed'),
          ],
          selected: _noted,
          onChanged: (next) {
            for (final mood in next.difference(_noted)) {
              _note(mood);
            }
          },
        ),
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          key: const ValueKey('breathe-done'),
          label: 'Done',
          expand: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  };
}

/// Controls on the scene, on something solid enough to read from.
class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlassPanel(
    material: GlassMaterial.thick,
    elevation: GlassElevation.floating,
    borderRadius: BorderRadius.circular(AppRadii.hero),
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// A ring of light behind the companion that fills with each breath.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.controller,
    required this.level,
    required this.active,
    required this.still,
    required this.centre,
    required this.dark,
  }) : super(repaint: controller.frame);

  final PetController controller;
  final double Function() level;
  final bool active;
  final bool still;
  final double centre;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    // Without motion the ring moves in quarters, with the count.
    final now = still ? (level() * 4).round() / 4 : level();
    final c = Offset(size.width / 2, size.height * centre);
    final full = math.min(size.width * .46, size.height * .235);
    final r = full * (.72 + .28 * now);
    final light = dark ? const Color(0xffffe6b8) : const Color(0xfffffaf0);
    final fill = Paint()..color = light.withValues(alpha: dark ? .16 : .34);
    canvas
      ..drawCircle(c, r, fill)
      ..drawCircle(c, r * .86, fill)
      ..drawCircle(
        c,
        full,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 2 : 1.2
          ..color = light.withValues(alpha: .7),
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.active != active ||
      old.still != still ||
      old.dark != dark ||
      old.centre != centre;
}
