import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/education_controller.dart';
import '../domain/article.dart';
import '../domain/article_picks.dart';
import 'article_art.dart';
import 'article_reader.dart';

/// Opens [article] over the whole screen, tab bar included.
Future<void> openArticle(BuildContext context, Article article) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleReaderScreen(article: article),
      ),
    );

/// An article to browse to.
class ArticleCard extends ConsumerWidget {
  const ArticleCard({super.key, required this.article});
  final Article article;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PictureCard(
    title: article.title,
    tone: article.tone,
    picture: PaperArt(article.scene, tone: article.tone),
    width: PictureShelf.width,
    height: PictureShelf.height,
    done: ref.watch(
      educationProgressProvider.select((read) => read.contains(article.id)),
    ),
    onTap: () => openArticle(context, article),
  );
}

/// A shelf of articles on one subject.
class ArticleShelf extends StatelessWidget {
  const ArticleShelf({
    super.key,
    required this.title,
    required this.articles,
    this.onSeeAll,
  });

  final String title;
  final List<Article> articles;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => PictureShelf(
    title: title,
    onSeeAll: onSeeAll,
    itemCount: articles.length,
    itemBuilder: (context, i) => ArticleCard(article: articles[i]),
  );
}

/// A card with the reason it was picked under it.
class PickCard extends StatelessWidget {
  const PickCard({super.key, required this.card, required this.reason});

  factory PickCard.article(ArticlePick pick) => PickCard(
    key: ValueKey('pick-${pick.article.id}'),
    card: ArticleCard(article: pick.article),
    reason: pick.reason,
  );

  final Widget card;
  final String reason;

  static TextStyle get _style => AppTextStyles.body(fontSize: 13, height: 1.3);

  /// Two lines and the gap above them, for [PictureShelf.below].
  static double captionHeight(BuildContext context) =>
      AppSpacing.sm + MediaQuery.textScalerOf(context).scale(13) * 1.3 * 2 + 2;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: PictureShelf.widthOf(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card,
        const SizedBox(height: AppSpacing.sm),
        Text(
          reason,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _style.copyWith(color: context.mutedColor),
        ),
      ],
    ),
  );
}

/// The look of a search field that opens one. The keyboard then has a page of
/// its own, clear of the tab bar.
class SearchPill extends StatelessWidget {
  const SearchPill({super.key, required this.hint, required this.onTap});
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.pill);
    return SpringPressable(
      onTap: onTap,
      growth: 4,
      semanticLabel: hint,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: GlassPanel(
        material: GlassMaterial.thin,
        borderRadius: radius,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Icon(AppIcons.search, size: 20, color: context.mutedColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                hint,
                style: AppTextStyles.body(
                  fontSize: 16,
                ).copyWith(color: context.mutedColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
