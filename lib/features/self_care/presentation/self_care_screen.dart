import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/breathing_pattern.dart';
import 'breath_session.dart';
import 'comfort_cards.dart';

/// Session lengths offered for a breathing practice.
const List<int> kBreathingMinutes = [1, 3, 5];

/// Self-care: a paced breathing guide, and comfort ideas with their sources.
class SelfCareScreen extends ConsumerStatefulWidget {
  const SelfCareScreen({super.key});

  @override
  ConsumerState<SelfCareScreen> createState() => _SelfCareScreenState();
}

class _SelfCareScreenState extends ConsumerState<SelfCareScreen>
    with SingleTickerProviderStateMixin {
  int _minutes = 3;
  bool _finished = false;
  late final _session = BreathSession(
    this,
    onFinished: () => setState(() => _finished = true),
  );

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  void _start() {
    setState(() => _finished = false);
    _session.start();
  }

  @override
  Widget build(BuildContext context) {
    final ideas = ref.watch(comfortIdeasProvider);
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final running = _session.running;
        return GlassPageScaffold(
          title: 'Self-care',
          bottomBar: PrimaryButton(
            key: const ValueKey('breathing-toggle'),
            label: running ? 'End session' : 'Start breathing',
            icon: running ? AppIcons.stop : AppIcons.play,
            outlined: running,
            onPressed: running ? _session.stop : _start,
          ),
          children: [
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                children: [
                  BreathOrb(session: _session, size: 208),
                  const SizedBox(height: AppSpacing.lg),
                  _Words(session: _session, finished: _finished),
                  const SizedBox(height: AppSpacing.xl),
                  // Set before a session, so they step back during one.
                  IgnorePointer(
                    ignoring: running,
                    child: AnimatedOpacity(
                      opacity: running ? 0.45 : 1,
                      duration: Motion.of(context)(AppDurations.fast),
                      child: Column(
                        children: [
                          SegmentedTabs<BreathingPattern>(
                            semanticLabel: 'Pattern',
                            segments: [
                              for (final pattern in BreathingPattern.values)
                                SegmentOption(
                                  value: pattern,
                                  label: pattern.name == 'fourSevenEight'
                                      ? pattern.rhythm
                                      : pattern.title.split(' ').first,
                                  semanticLabel: pattern.title,
                                ),
                            ],
                            value: _session.pattern,
                            onChanged: running
                                ? null
                                : (pattern) {
                                    _session.pattern = pattern;
                                    setState(() => _finished = false);
                                  },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          SegmentedTabs<int>(
                            semanticLabel: 'Session length',
                            segments: [
                              for (final m in kBreathingMinutes)
                                SegmentOption(value: m, label: '$m\u00a0min'),
                            ],
                            value: _minutes,
                            onChanged: running
                                ? null
                                : (m) {
                                    _session.length = Duration(minutes: m);
                                    setState(() => _minutes = m);
                                  },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'For relaxation only. $breathingSafetyNote',
              textAlign: TextAlign.center,
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
            const SectionGap(large: true),
            PictureShelf(
              title: 'Comfort',
              itemCount: ideas.length,
              itemBuilder: (context, i) => ComfortCard(idea: ideas[i]),
            ),
            const SectionGap(),
            const ComfortGuidance(),
          ],
        );
      },
    );
  }
}

class _Words extends StatelessWidget {
  const _Words({required this.session, required this.finished});
  final BreathSession session;
  final bool finished;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: session.beat,
    builder: (context, beat, _) {
      final running = session.running;
      return Column(
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              running
                  ? beat.$1?.label ?? ''
                  : finished
                  ? 'Session complete'
                  : session.pattern.title,
              key: const ValueKey('breathing-words'),
              textAlign: TextAlign.center,
              style: AppTextStyles.heading(fontSize: 26),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ExcludeSemantics(
            excluding: running,
            child: Text(
              running
                  ? '${beat.$2}  ·  ${clockText(session.remaining)} left'
                  : finished
                  ? 'Notice how you feel now.'
                  : session.pattern.description,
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
          ),
        ],
      );
    },
  );
}
