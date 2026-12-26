import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tones.dart';
import '../../../widgets/widgets.dart';
import '../../education/application/article_picks_provider.dart';
import '../../education/education_screen.dart';
import '../../education/presentation/article_shelf.dart';
import '../../health/domain/self_checks.dart';
import '../../health/health_screen.dart';
import '../../health/presentation/bleeding_detail_sheet.dart';
import '../../health/presentation/breast_check_screen.dart';
import '../../health/presentation/conditions.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../health/presentation/self_check_screen.dart';
import '../../self_care/presentation/comfort_cards.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/care_shelves.dart';
import 'breathe_screen.dart';
import '../../relax/feature_routes.dart';

/// One shelf of the Care tab. Built only when it is scrolled to.
class CareShelfView extends ConsumerWidget {
  const CareShelfView({
    super.key,
    required this.shelf,
    required this.stage,
    required this.loss,
    this.companion,
  });

  final CareShelf shelf;
  final LifeStage stage;
  final bool loss;

  /// The companion's name, or null where there is none.
  final String? companion;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (shelf) {
    CareShelf.today => _today(ref),
    CareShelf.comfort => _comfort(context, ref),
    CareShelf.conditions => ConditionShelf(
      onSeeAll: () => ConditionsScreen.open(context),
    ),
    CareShelf.check => _check(context),
    _ => ArticleShelf(
      title: shelf.title,
      articles: [for (final id in careArticles(shelf, stage)) ?articleById(id)],
      onSeeAll: () => EducationScreen.open(
        context,
        title: shelf.title,
        categories: _subjects,
      ),
    ),
  };

  Set<ArticleCategory> get _subjects => switch (shelf) {
    CareShelf.fertility => {
      ArticleCategory.fertility,
      if (stage == LifeStage.tryingToConceive)
        ArticleCategory.pregnancy
      else
        ArticleCategory.contraception,
    },
    CareShelf.lifeStages when stage == LifeStage.pregnant => const {
      ArticleCategory.pregnancy,
    },
    CareShelf.lifeStages when stage == LifeStage.postpartum => const {
      ArticleCategory.pregnancy,
      ArticleCategory.contraception,
    },
    CareShelf.lifeStages => const {ArticleCategory.lifeStages},
    _ => const {
      ArticleCategory.basics,
      ArticleCategory.symptoms,
      ArticleCategory.nutrition,
      ArticleCategory.wellbeing,
    },
  };

  Widget _today(WidgetRef ref) {
    final picks = ref.watch(articlePicksProvider);
    if (picks.isEmpty) return const SizedBox.shrink();
    return Builder(
      builder: (context) => PictureShelf(
        title: shelf.title,
        onSeeAll: () => EducationScreen.open(context),
        below: PickCard.captionHeight(context),
        itemCount: picks.length,
        itemBuilder: (_, i) => PickCard.article(picks[i]),
      ),
    );
  }

  Widget _comfort(BuildContext context, WidgetRef ref) {
    final ideas = ref.watch(comfortIdeasProvider);
    return PictureShelf(
      title: shelf.title,
      onSeeAll: () => context.push(AppRoutes.selfCare),
      itemCount: ideas.length + 3,
      itemBuilder: (context, i) => i == 0
          ? PictureCard(
              key: const ValueKey('care-relax'),
              title: 'Rain, waves and other sounds',
              tone: AppTone.blue,
              symbol: 'relax_sounds',
              width: PictureShelf.width,
              height: PictureShelf.height,
              onTap: () => context.push(relaxPath),
            )
          : i == 2
          ? PictureCard(
              key: const ValueKey('care-courses'),
              title: 'Short courses',
              tone: AppTone.violet,
              symbol: 'course',
              width: PictureShelf.width,
              height: PictureShelf.height,
              onTap: () => context.push(coursesPath),
            )
          : i == 1
          ? PictureCard(
              key: const ValueKey('care-breathe'),
              title: companion == null ? 'Breathe' : 'Breathe with $companion',
              tone: AppTone.teal,
              symbol: 'breathing',
              width: PictureShelf.width,
              height: PictureShelf.height,
              onTap: () => companion == null
                  ? context.push(AppRoutes.selfCare)
                  : BreatheScreen.open(context),
            )
          : ComfortCard(idea: ideas[i - 3]),
    );
  }

  Widget _check(BuildContext context) {
    // The question sets are about periods, so they wait until there are some.
    final questions =
        !loss && stage != LifeStage.pregnant && stage != LifeStage.postpartum;
    PictureCard card(
      String title,
      String symbol,
      AppTone tone,
      VoidCallback onTap,
    ) => PictureCard(
      title: title,
      tone: tone,
      symbol: symbol,
      width: PictureShelf.width,
      height: PictureShelf.height,
      onTap: onTap,
    );
    final help = card(
      'When to get help',
      'help_now',
      AppTone.sage,
      () => stage == LifeStage.pregnant
          ? context.push(AppRoutes.pregnancyHelp)
          : showGetHelpSheet(context),
    );
    final cards = [
      // First where the question sets are not offered: there it matters most.
      if (!questions) help,
      const BreastCheckCard(),
      if (questions)
        for (final check in selfChecks) SelfCheckCard(check: check),
      card(
        'Pain history',
        'pain_diary',
        AppTone.clay,
        () => HealthScreen.open(context, HealthTab.pain),
      ),
      card(
        'Pain map',
        'pain_map',
        AppTone.clay,
        () => context.push(AppRoutes.painMap),
      ),
      card(
        'Bleeding detail',
        'bleeding',
        AppTone.rose,
        () => showBleedingDetailSheet(context),
      ),
      card(
        'Medicines',
        'medicine',
        AppTone.blue,
        () => context.push(AppRoutes.medicines),
      ),
      if (questions) help,
    ];
    return PictureShelf(
      title: shelf.title,
      onSeeAll: () => context.push(AppRoutes.health),
      itemCount: cards.length,
      itemBuilder: (_, i) => cards[i],
    );
  }
}
