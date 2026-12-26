import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/gentle_positions.dart';
import 'breath_session.dart';
import 'comfort_cards.dart';

extension on GentlePosition {
  ArtScene get scene => switch (this) {
    GentlePosition.kneesToChest => ArtScene.kneesToChest,
    GentlePosition.childsPose => ArtScene.childsPose,
    GentlePosition.catStretch => ArtScene.catStretch,
    GentlePosition.sideRest => ArtScene.sideRest,
  };

  AppTone get tone => switch (this) {
    GentlePosition.kneesToChest => AppTone.teal,
    GentlePosition.childsPose => AppTone.violet,
    GentlePosition.catStretch => AppTone.rose,
    GentlePosition.sideRest => AppTone.blue,
  };
}

/// Four positions, a minute each, on slow breaths.
///
/// It goes from one to the next by itself, because nobody folded over a cushion
/// wants to reach for a phone. Nothing about it is recorded.
class MovementScreen extends StatefulWidget {
  const MovementScreen({super.key});

  /// Other pages offer this at any time. Where the positions do not suit, in a
  /// pregnancy and after one, it opens the plain idea to move a little instead.
  static Future<void> open(BuildContext context) {
    final suits = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(comfortIdeasProvider).contains(ComfortIdea.positions);
    if (!suits) return ComfortIdeaScreen.open(context, ComfortIdea.walk);
    return Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => const MovementScreen()));
  }

  @override
  State<MovementScreen> createState() => _MovementScreenState();
}

class _MovementScreenState extends State<MovementScreen>
    with SingleTickerProviderStateMixin {
  late final _session = BreathSession(this, onFinished: _next)
    ..length = positionLength;
  final _scroll = ScrollController();

  GentlePosition _position = GentlePosition.values.first;
  bool _done = false;

  @override
  void dispose() {
    _session.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _start() {
    setState(() => _done = false);
    _session.start(lead: positionLead);
  }

  void _next() {
    final next = _position.index + 1;
    if (next == GentlePosition.values.length) {
      setState(() {
        _done = true;
        _position = GentlePosition.values.first;
      });
      return;
    }
    setState(() => _position = GentlePosition.values[next]);
    _session.start(lead: positionLead);
  }

  /// Any one of them can be picked, on its own or to go on from.
  void _pick(GentlePosition position) {
    final wasRunning = _session.running;
    _session.stop();
    setState(() {
      _position = position;
      _done = false;
    });
    if (wasRunning) _session.start(lead: positionLead);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: Motion.of(context)(AppDurations.normal),
        curve: AppCurves.out,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) => GlassPageScaffold(
      title: 'Gentle movement',
      controller: _scroll,
      bottomBar: GlassButton(
        key: const ValueKey('movement-toggle'),
        label: _session.running
            ? 'Pause'
            : _session.paused
            ? 'Carry on'
            : 'Start',
        icon: _session.running ? AppIcons.pause : AppIcons.play,
        kind: _session.running
            ? GlassButtonKind.tonal
            : GlassButtonKind.primary,
        expand: true,
        onPressed: _session.running
            ? _session.pause
            : _session.paused
            ? _session.resume
            : _start,
      ),
      children: [
        BlurSwap(
          child: PictureHeader(
            key: ValueKey(_position),
            scene: _position.scene,
            tone: _position.tone,
            height: 220,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _Words(session: _session, position: _position, done: _done),
        const SectionGap(large: true),
        const SectionHeader(title: 'Four positions'),
        PictureGrid(
          itemCount: GentlePosition.values.length,
          itemBuilder: (context, i, width) {
            final position = GentlePosition.values[i];
            final now = position == _position && !_done;
            return PictureCard(
              key: ValueKey('position-${position.name}'),
              title: position.title,
              eyebrow: now ? 'Now' : null,
              tone: position.tone,
              picture: PaperArt(position.scene, tone: position.tone),
              width: width,
              height: 164,
              onTap: () => _pick(position),
            );
          },
        ),
        const SectionGap(),
        Text(
          gentleMovementNote,
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.inkColor),
        ),
        const SourceLinks(sources: gentleMovementSources),
        const SectionGap(),
        const ComfortGuidance(),
      ],
    ),
  );
}

/// What to do, and the breath to do it on.
class _Words extends StatelessWidget {
  const _Words({
    required this.session,
    required this.position,
    required this.done,
  });

  final BreathSession session;
  final GentlePosition position;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final going = session.running || session.paused;
    final title = AppTextStyles.heading(
      fontSize: 26,
    ).copyWith(color: context.inkColor);
    final body = AppTextStyles.body(
      fontSize: 16,
      height: 1.45,
    ).copyWith(color: context.mutedColor);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(done ? 'That is all four' : position.title, style: title),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          done ? 'Rest for as long as you like.' : position.how,
          style: body,
        ),
      ],
    );
    if (!going) return words;
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4;
    final breath = ValueListenableBuilder(
      valueListenable: session.beat,
      builder: (context, beat, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              beat.$1?.label ?? 'Get comfortable',
              key: const ValueKey('movement-breath'),
              style: AppTextStyles.title3.copyWith(color: context.inkColor),
            ),
          ),
          ExcludeSemantics(
            child: Text(
              beat.$1 == null
                  ? '${beat.$2}'
                  : '${beat.$2}  ·  ${clockText(session.remaining)} left',
              style: body.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        words,
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Row(
            children: [
              BreathOrb(session: session, size: large ? 64 : 92),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: breath),
            ],
          ),
        ),
      ],
    );
  }
}
