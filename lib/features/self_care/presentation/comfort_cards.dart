import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../education/article_sources.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../relax/feature_routes.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/comfort_tips.dart';
import 'movement_screen.dart';

/// Something to do for comfort now, as a card.
enum ComfortIdea {
  warmth('Warmth', 'comfort', ArtScene.hotWaterBottle, AppTone.clay),

  /// Opens Relax. Second, so it stands beside breathing on the Care tab.
  sounds('Calming sounds', 'relax_sounds', ArtScene.moonHills, AppTone.blue),
  positions(
    'Gentle movement for cramps',
    'stretching',
    ArtScene.childsPose,
    AppTone.violet,
  ),
  walk('Move a little', 'gentle_movement', ArtScene.path, AppTone.sage),
  rest('Rest', 'rest_and_relax', ArtScene.bath, AppTone.blue),
  drink('Something to drink', 'water', ArtScene.teaCup, AppTone.honey);

  const ComfortIdea(this.title, this.symbol, this.scene, this.tone);
  final String title;

  /// On the card, by `AppSymbol` name.
  final String symbol;

  /// On its own page.
  final ArtScene scene;
  final AppTone tone;

  ComfortTip get tip => comfortTips.firstWhere(
    (tip) =>
        tip.kind ==
        switch (this) {
          warmth => ComfortTipKind.heat,
          positions || walk => ComfortTipKind.movement,
          rest || sounds => ComfortTipKind.rest,
          drink => ComfortTipKind.hydration,
        },
  );
}

/// The ideas that suit now. The positions are for period cramps. Nobody checked
/// them for a pregnancy or the weeks after one, so they are left out there.
final comfortIdeasProvider = Provider<List<ComfortIdea>>((ref) {
  final stage = ref.watch(estimatePolicyProvider).stage;
  final positions =
      stage != LifeStage.pregnant && stage != LifeStage.postpartum;
  return [
    for (final idea in ComfortIdea.values)
      if (positions || idea != ComfortIdea.positions) idea,
  ];
});

class ComfortCard extends StatelessWidget {
  const ComfortCard({
    super.key,
    required this.idea,
    this.width = PictureShelf.width,
  });

  final ComfortIdea idea;
  final double width;

  @override
  Widget build(BuildContext context) => PictureCard(
    key: ValueKey('comfort-${idea.name}'),
    title: idea.title,
    tone: idea.tone,
    symbol: idea.symbol,
    width: width,
    height: PictureShelf.height,
    onTap: () => switch (idea) {
      ComfortIdea.sounds => context.push(relaxPath),
      ComfortIdea.positions => MovementScreen.open(context),
      _ => ComfortIdeaScreen.open(context, idea),
    },
  );
}

/// One idea: its picture, a few plain words, and where they come from.
class ComfortIdeaScreen extends StatelessWidget {
  const ComfortIdeaScreen({super.key, required this.idea});
  final ComfortIdea idea;

  static Future<void> open(BuildContext context, ComfortIdea idea) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => ComfortIdeaScreen(idea: idea)),
      );

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Comfort',
    children: [
      PictureHeader(scene: idea.scene, tone: idea.tone),
      const SizedBox(height: AppSpacing.xl),
      Semantics(
        header: true,
        child: Text(idea.title, style: AppTextStyles.heading(fontSize: 30)),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        idea.tip.body,
        style: AppTextStyles.body(
          fontSize: 17,
          height: 1.5,
        ).copyWith(color: context.inkColor),
      ),
      const SizedBox(height: AppSpacing.md),
      SourceLinks(sources: idea.tip.sources),
      const SectionGap(),
      const ComfortGuidance(),
    ],
  );
}

/// When comfort is not enough. Always written out.
class ComfortGuidance extends StatelessWidget {
  const ComfortGuidance({super.key});

  @override
  Widget build(BuildContext context) => InfoBanner(
    title: ComfortCareGuidance.title,
    symbol: 'help_now',
    message: [
      ...ComfortCareGuidance.points,
      ComfortCareGuidance.disclaimer,
    ].join('\n\n'),
    actionLabel: 'Get help',
    onAction: () => showGetHelpSheet(context),
  );
}

/// The pages some words are taken from, to open in a browser.
class SourceLinks extends StatelessWidget {
  const SourceLinks({super.key, required this.sources});
  final List<ArticleSource> sources;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.lg,
    children: [
      for (final source in sources)
        Pressable(
          semanticLabel: 'Source: ${source.publisher}, ${source.title}',
          excludeChildSemantics: true,
          onTap: () => unawaited(
            launchUrl(
              Uri.parse(source.url),
              mode: LaunchMode.externalApplication,
            ).catchError((Object _) => false),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(AppIcons.external, size: 14, color: context.accent.text),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${source.publisher}: ${source.title}',
                    style: AppTextStyles.body(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.accent.text),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}
