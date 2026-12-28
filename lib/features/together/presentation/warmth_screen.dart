import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../self_care/domain/gentle_positions.dart';
import '../../self_care/presentation/comfort_cards.dart'
    show SourceLinks, positionsSuitProvider;
import '../data/together_sources.dart';
import 'together_kit.dart';

/// Warm hands, a hot water bottle, and stretching side by side. Every one of
/// them starts with a question, and "not today" is an answer.
class WarmthScreen extends ConsumerWidget {
  const WarmthScreen({super.key});

  static const _ideas = [
    (
      'shoulder_rub',
      'Five minutes for shoulders',
      [
        'Sit one behind the other. Warm your hands first.',
        'Go slowly, on the soft parts and never on the bone.',
        '"Softer", "firmer" and "stop" are the only words anybody needs.',
      ],
    ),
    (
      'thumbs_meet',
      'A hand, properly held',
      [
        'Hold out a hand, palm up, and let it be heavy.',
        'Small circles with both thumbs, from the wrist to each finger.',
        'Finish by holding it still for three breaths.',
      ],
    ),
    (
      'comfort',
      'Something warm',
      [
        'Fill a hot water bottle, and wrap it in a towel.',
        'Check that it is warm and not hot, then ask where they would like it.',
        'Feet, lap and lower back are all good answers.',
      ],
    ),
  ];

  static const _scenes = {
    GentlePosition.kneesToChest: ArtScene.kneesToChest,
    GentlePosition.childsPose: ArtScene.childsPose,
    GentlePosition.catStretch: ArtScene.catStretch,
    GentlePosition.sideRest: ArtScene.sideRest,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassPageScaffold(
    title: 'Massage and warmth',
    children: [
      const PictureHeader(
        scene: ArtScene.warmTowels,
        tone: AppTone.peach,
        height: 176,
      ),
      const SizedBox(height: AppSpacing.xl),
      Text(
        'Ask first',
        style: AppTextStyles.headline.copyWith(
          color: AppTone.peach.of(context).ink,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      Semantics(
        header: true,
        child: WholeWords(
          'Would this feel good, or not today?',
          style: AppTextStyles.title1.copyWith(color: context.inkColor),
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      for (final (symbol, title, steps) in _ideas) ...[
        _Steps(symbol: symbol, title: title, steps: steps),
        const SizedBox(height: AppSpacing.md),
      ],
      if (ref.watch(positionsSuitProvider)) ...[
        const SectionGap(),
        const SectionHeader(
          title: 'Side by side on the floor',
          subtitle: 'Six slow breaths in each. Stop if anything hurts.',
        ),
        for (final position in GentlePosition.values) ...[
          _Position(position: position, scene: _scenes[position]!),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
      const SectionGap(),
      const WhereFrom(
        text: warmthOrigin,
        sources: SourceLinks(sources: [touchReview, massageStudy]),
      ),
    ],
  );
}

/// The honest line under an activity.
class WhereFrom extends StatelessWidget {
  const WhereFrom({super.key, required this.text, required this.sources});
  final String text;
  final Widget sources;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: 'Where this comes from'),
      SmallPrint(text),
      sources,
    ],
  );
}

class _Steps extends StatelessWidget {
  const _Steps({
    required this.symbol,
    required this.title,
    required this.steps,
  });
  final String symbol;
  final String title;
  final List<String> steps;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSymbol(symbol, size: 72),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTextStyles.title3.copyWith(color: context.inkColor),
          ),
        ),
        for (final step in steps)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              step,
              style: AppTextStyles.callout.copyWith(color: context.inkColor),
            ),
          ),
      ],
    ),
  );
}

class _Position extends StatelessWidget {
  const _Position({required this.position, required this.scene});
  final GentlePosition position;
  final ArtScene scene;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          position.title,
          style: AppTextStyles.headline.copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        SmallPrint(position.how),
      ],
    );
    final radius = BorderRadius.circular(AppRadii.control);
    final picture = ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppTone.teal.of(context).wash,
          ),
        ),
        child: PaperArt(scene, tone: AppTone.teal),
      ),
    );
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: textGrowth(context) > 1.4
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 120, child: picture),
                const SizedBox(height: AppSpacing.md),
                words,
              ],
            )
          : Row(
              children: [
                SizedBox(width: 118, height: 96, child: picture),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: words),
              ],
            ),
    );
  }
}
