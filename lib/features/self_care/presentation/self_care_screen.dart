import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../education/article_sources.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../domain/breathing_pattern.dart';
import '../domain/comfort_tips.dart';

/// Session lengths offered for a breathing practice.
const List<int> kBreathingMinutes = [1, 3, 5];

/// Self-care: a paced-breathing guide and sourced comfort ideas.
///
/// The guide is driven by one elapsed time through
/// [BreathingPattern.positionAt], so the orb, the instruction and the count
/// can never disagree. With reduced motion the orb holds still and the
/// instruction and countdown carry the rhythm on their own.
class SelfCareScreen extends StatefulWidget {
  const SelfCareScreen({super.key});

  @override
  State<SelfCareScreen> createState() => _SelfCareScreenState();
}

class _SelfCareScreenState extends State<SelfCareScreen>
    with SingleTickerProviderStateMixin {
  BreathingPattern _pattern = BreathingPattern.calm;
  int _minutes = 3;
  late final Ticker _ticker = createTicker(_onTick);
  final Stopwatch _watch = Stopwatch();
  Duration _elapsed = Duration.zero;
  int _lastStep = -1;
  bool _finished = false;

  bool get _running => _ticker.isActive;
  Duration get _session => Duration(
    seconds: _pattern
        .totalFor(_pattern.cyclesFor(Duration(minutes: _minutes)))
        .inSeconds,
  );

  void _onTick(Duration _) {
    final elapsed = _watch.elapsed;
    if (elapsed >= _session) {
      _stop(finished: true);
      return;
    }
    final position = _pattern.positionAt(elapsed);
    final step = position.completedCycles * 100 + position.stepIndex;
    if (step != _lastStep) {
      _lastStep = step;
      if (_lastStep != 0) Haptics.selection();
    }
    setState(() => _elapsed = elapsed);
  }

  void _start() {
    _watch
      ..reset()
      ..start();
    _lastStep = -1;
    _finished = false;
    _ticker.start();
    setState(() => _elapsed = Duration.zero);
  }

  void _stop({bool finished = false}) {
    _ticker.stop();
    _watch.stop();
    setState(() {
      _finished = finished;
      _elapsed = Duration.zero;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final position = _pattern.positionAt(_elapsed);
    final remaining = _session - _elapsed;
    return GlassPageScaffold(
      title: 'Self-care',
      bottomBar: PrimaryButton(
        key: const ValueKey('breathing-toggle'),
        label: _running ? 'End session' : 'Start breathing',
        icon: _running ? AppIcons.stop : AppIcons.play,
        outlined: _running,
        onPressed: _running ? _stop : _start,
      ),
      children: [
        Text('Take a few minutes.', style: AppTextStyles.heading(fontSize: 30)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Paced breathing for a calmer moment. For relaxation only.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              _BreathOrb(position: _running ? position : null),
              const SizedBox(height: AppSpacing.lg),
              Semantics(
                liveRegion: true,
                child: Text(
                  _running
                      ? position.step.phase.label
                      : _finished
                      ? 'Session complete'
                      : _pattern.title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.heading(fontSize: 26),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _running
                    ? '${position.countdown}  ·  ${_clock(remaining)} left'
                    : _finished
                    ? 'Notice how you feel now.'
                    : '${_pattern.rhythm}  ·  ${_clock(_session)}',
                textAlign: TextAlign.center,
                style:
                    AppTextStyles.body(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ).copyWith(
                      color: context.mutedColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
        ),
        const SectionGap(),
        IgnorePointer(
          ignoring: _running,
          child: AnimatedOpacity(
            opacity: _running ? 0.45 : 1,
            duration: Motion.of(context)(AppDurations.fast),
            child: GlassGroup(
              title: 'Pattern',
              children: [
                for (final pattern in BreathingPattern.values)
                  ListRow(
                    key: ValueKey('pattern-${pattern.name}'),
                    icon: AppIcons.breath,
                    title: pattern.title,
                    subtitle: pattern.description,
                    showDivider: false,
                    semanticValue: pattern == _pattern
                        ? 'Selected'
                        : 'Not selected',
                    trailing: pattern == _pattern
                        ? Icon(AppIcons.check, color: context.accent.text)
                        : null,
                    onTap: () => setState(() {
                      _pattern = pattern;
                      _finished = false;
                    }),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        IgnorePointer(
          ignoring: _running,
          child: SegmentedTabs<int>(
            semanticLabel: 'Session length',
            segments: [
              for (final m in kBreathingMinutes)
                SegmentOption(value: m, label: '$m min'),
            ],
            value: _minutes,
            onChanged: _running ? null : (m) => setState(() => _minutes = m),
          ),
        ),
        const SectionGap(large: true),
        const _ComfortSection(),
      ],
    );
  }
}

String _clock(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// A soft glass orb that grows on the in-breath and settles on the out-breath.
class _BreathOrb extends StatelessWidget {
  const _BreathOrb({required this.position});

  /// Null when idle.
  final BreathPosition? position;

  double _scale(bool reduced) {
    final p = position;
    if (p == null || reduced) return 0.78;
    final eased = Curves.easeInOutSine.transform(p.stepProgress);
    return switch (p.step.phase) {
      BreathPhase.inhale => 0.62 + 0.38 * eased,
      BreathPhase.holdIn => 1.0,
      BreathPhase.exhale => 1.0 - 0.38 * eased,
      BreathPhase.holdOut => 0.62,
    };
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.of(context).reduced;
    final accent = context.accent;
    final scale = _scale(reduced);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Track ring: where the orb is heading at full breath.
            Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: accent.border, width: 1.2),
              ),
            ),
            Transform.scale(
              scale: scale,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.3, -0.4),
                    radius: 0.95,
                    colors: [
                      Color.lerp(accent.surface, Colors.white, 0.55)!,
                      accent.surface,
                      Color.lerp(accent.surface, accent.fill, 0.35)!,
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.fill.withValues(alpha: 0.22),
                      blurRadius: 36,
                      spreadRadius: -6,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: CustomPaint(painter: _SpecularPainter()),
              ),
            ),
            if (position != null)
              SizedBox.square(
                dimension: 220,
                child: CustomPaint(
                  painter: _StepArcPainter(
                    progress: position!.stepProgress,
                    color: accent.fill,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The lit top edge that makes the orb read as a glass bead.
class _SpecularPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.9),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawOval(rect.deflate(1), paint);
  }

  @override
  bool shouldRepaint(_SpecularPainter oldDelegate) => false;
}

/// Progress through the current step, drawn on the track ring.
class _StepArcPainter extends CustomPainter {
  _StepArcPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0, 1),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StepArcPainter old) =>
      old.progress != progress || old.color != color;
}

class _ComfortSection extends StatelessWidget {
  const _ComfortSection();

  static IconData _icon(ComfortTipKind kind) => switch (kind) {
    ComfortTipKind.heat => AppIcons.hotFlash,
    ComfortTipKind.movement => AppIcons.exercise,
    ComfortTipKind.rest => AppIcons.sleep,
    ComfortTipKind.hydration => AppIcons.water,
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: const SectionHeader(
            title: 'Comfort ideas',
            subtitle: 'General self-care, from NHS guidance',
          ),
        ),
        for (final tip in comfortTips) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _IconTile(icon: _icon(tip.kind)),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tip.title,
                        style: AppTextStyles.body(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: context.inkColor),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        tip.body,
                        style: AppTextStyles.body(
                          fontSize: 14,
                          height: 1.5,
                        ).copyWith(color: context.mutedColor),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (final source in tip.sources)
                            _SourceLink(source: source),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const SizedBox(height: AppSpacing.sm),
        InfoBanner(
          title: ComfortCareGuidance.title,
          icon: AppIcons.clinician,
          message: [
            ...ComfortCareGuidance.points,
            ComfortCareGuidance.disclaimer,
          ].join('\n\n'),
          actionLabel: 'Get help',
          onAction: () => showGetHelpSheet(context),
        ),
      ],
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: accent.surface,
        borderRadius: BorderRadius.circular(AppRadii.tile + 3),
      ),
      child: Icon(icon, size: 20, color: accent.text),
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.source});
  final ArticleSource source;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      semanticLabel: 'Source: ${source.publisher}, ${source.title}',
      onTap: () => unawaited(
        launchUrl(Uri.parse(source.url), mode: LaunchMode.externalApplication),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.external, size: 14, color: context.accent.text),
            const SizedBox(width: AppSpacing.xs),
            Text(
              source.publisher,
              style: AppTextStyles.body(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.accent.text),
            ),
          ],
        ),
      ),
    );
  }
}
