import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../education/domain/article.dart';
import '../../education/domain/article_library.dart';
import '../../education/presentation/article_shelf.dart';
import '../application/health_controller.dart';
import '../domain/condition_packs.dart';
import 'get_help_sheet.dart';
import 'health_widgets.dart';

extension on ConditionPack {
  ArtScene get scene => switch (id) {
    'pcos' => ArtScene.flower,
    'endometriosis' => ArtScene.hotWaterBottle,
    'pmdd' => ArtScene.umbrella,
    'perimenopause' => ArtScene.leaves,
    'thyroid' => ArtScene.sunWindow,
    'heavy_bleeding' => ArtScene.blanket,
    _ => ArtScene.moonHills,
  };
}

/// Marks a condition as the person's own, or takes that back. Saved at once.
Future<void> toggleCondition(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  try {
    await ref.read(myConditionsProvider.notifier).toggle(id);
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save that. Please try again.',
        kind: ToastKind.error,
      );
    }
  }
}

/// Every condition as a pill. A tap says it applies, another takes it back.
class ConditionPills extends ConsumerWidget {
  const ConditionPills({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myConditionsProvider);
    return AppCard(
      padding: AppInsets.compactCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const HealthHeading(
            'Any that apply to you',
            note: 'It changes what CycleCare suggests. Kept on this phone.',
          ),
          const SizedBox(height: AppSpacing.xs),
          // Names of conditions are long: past this they break mid-word.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.6,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final pack in conditionPacks)
                  ItemPill(
                    key: ValueKey('condition-${pack.id}'),
                    label: pack.name,
                    icon: pack.icon,
                    tone: AppTone.clay,
                    selected: mine.contains(pack.id),
                    onTap: () => toggleCondition(context, ref, pack.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A shelf of the conditions, the person's own first.
class ConditionShelf extends ConsumerWidget {
  const ConditionShelf({super.key, this.title = 'Conditions', this.onSeeAll});
  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myConditionsProvider);
    final packs = [
      ...conditionPacks.where((p) => mine.contains(p.id)),
      ...conditionPacks.where((p) => !mine.contains(p.id)),
    ];
    return PictureShelf(
      title: title,
      onSeeAll: onSeeAll,
      itemCount: packs.length,
      itemBuilder: (context, i) {
        final pack = packs[i];
        return PictureCard(
          key: ValueKey('condition-card-${pack.id}'),
          title: pack.name,
          eyebrow: mine.contains(pack.id) ? 'Yours' : null,
          tone: AppTone.clay,
          picture: PaperArt(pack.scene, tone: AppTone.clay),
          width: PictureShelf.width,
          height: PictureShelf.height,
          onTap: () => Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(
              builder: (_) => ConditionScreen(pack: pack),
            ),
          ),
        );
      },
    );
  }
}

/// "See all": say which apply, open each one, read around them.
class ConditionsScreen extends StatelessWidget {
  const ConditionsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const ConditionsScreen()));

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Conditions',
    children: [
      const ConditionPills(),
      const SectionGap(),
      const ConditionShelf(title: 'About each one'),
      const SectionGap(),
      ArticleShelf(
        title: 'Articles',
        articles: [
          for (final article in kArticles)
            if (article.category == ArticleCategory.conditions) article,
        ],
      ),
    ],
  );
}

/// One condition: what it is, when to see someone, and what choosing it does.
class ConditionScreen extends ConsumerWidget {
  const ConditionScreen({super.key, required this.pack});
  final ConditionPack pack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(myConditionsProvider).contains(pack.id);
    final articles = [for (final id in pack.articleIds) ?articleById(id)];
    return GlassPageScaffold(
      title: 'Condition',
      children: [
        PictureHeader(scene: pack.scene, tone: AppTone.clay),
        const SizedBox(height: AppSpacing.xl),
        Semantics(
          header: true,
          child: Text(
            pack.name,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.6),
            style: AppTextStyles.heading(fontSize: 28),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(pack.subtitle, style: healthBody(context, muted: true)),
        const SizedBox(height: AppSpacing.lg),
        SwitchRow(
          title: 'This applies to me',
          description: 'Kept on this phone.',
          value: chosen,
          showDivider: false,
          onChanged: (_) => toggleCondition(context, ref, pack.id),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(pack.summary, style: healthBody(context)),
        const SectionGap(),
        const HealthHeading('Common signs'),
        HealthBullets(pack.signs),
        const SectionGap(),
        InfoBanner(
          icon: AppIcons.clinician,
          title: 'When to see someone',
          message: pack.seeSomeone,
          actionLabel: 'Get help now',
          onAction: () => showGetHelpSheet(context),
        ),
        const SectionGap(),
        const HealthHeading('What logging adds'),
        Text(pack.tracking, style: healthBody(context)),
        if (pack.reminders.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Reminders that may help: ${pack.reminders.join('. ')}.',
            style: healthBody(context, muted: true),
          ),
        ],
        const SectionGap(),
        ArticleShelf(title: 'Read more', articles: articles),
      ],
    );
  }
}
