import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../application/education_controller.dart';
import '../application/library_rules.dart';
import '../article_sources.dart';
import '../domain/article.dart';
import '../domain/article_block.dart';
import '../domain/article_library.dart';
import '../domain/article_search.dart';
import 'article_art.dart';
import 'article_shelf.dart';

/// Saves or lets go of [article], and says which.
void toggleBookmark(BuildContext context, WidgetRef ref, Article article) {
  final added = ref
      .read(educationBookmarksProvider.notifier)
      .toggle(article.id);
  showAppToast(
    context,
    message: added ? 'Saved' : 'Removed from saved',
    kind: added ? ToastKind.success : ToastKind.info,
  );
}

class ArticleReaderScreen extends ConsumerStatefulWidget {
  const ArticleReaderScreen({super.key, required this.article});

  final Article article;

  @override
  ConsumerState<ArticleReaderScreen> createState() =>
      ArticleReaderScreenState();
}

class ArticleReaderScreenState extends ConsumerState<ArticleReaderScreen> {
  /// How far down the page the reader is, 0 to 1. A notifier, so scrolling
  /// repaints the thin line and never rebuilds the article.
  final _progress = ValueNotifier<double>(0);

  /// One key per section heading, for jumping to it.
  late final Map<ArticleHeading, GlobalKey> _sections = {
    for (final block in widget.article.blocks.whereType<ArticleHeading>())
      block: GlobalKey(),
  };

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis == Axis.vertical && metrics.maxScrollExtent > 0) {
      _progress.value = (metrics.pixels / metrics.maxScrollExtent).clamp(0, 1);
    }
    return false;
  }

  void _jumpTo(ArticleHeading heading) {
    final target = _sections[heading]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: Motion.of(context)(AppDurations.normal),
      curve: AppCurves.out,
      alignment: 0.05,
    );
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Deferred to after the first frame: writing provider state during the
    // build that opened this route would rebuild the list underneath us
    // mid-frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(educationProgressProvider.notifier).markRead(widget.article.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final article = widget.article;
    final roles = article.tone.of(context);
    final bookmarked = ref.watch(
      educationBookmarksProvider.select((ids) => ids.contains(article.id)),
    );
    final afterLoss = ref.watch(afterLossProvider);
    final related = [
      for (final other in relatedArticles(article, kArticles))
        if (!afterLoss || !kNotAfterLoss.contains(other.category)) other,
    ];
    final (lead, sections) = _split(article.blocks);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(article.category.label),
        actions: [
          IconButton(
            onPressed: () => toggleBookmark(context, ref, article),
            tooltip: bookmarked ? 'Remove bookmark' : 'Save article',
            icon: Icon(
              bookmarked ? AppIcons.bookmarkFilled : AppIcons.bookmark,
              color: bookmarked ? roles.ink : context.mutedColor,
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
          return Column(
            children: [
              ExcludeSemantics(
                child: ValueListenableBuilder<double>(
                  valueListenable: _progress,
                  builder: (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 2,
                    color: roles.solid,
                    backgroundColor: Colors.transparent,
                  ),
                ),
              ),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      AppSpacing.xs,
                      gutter,
                      AppSpacing.huge + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        // A comfortable reading measure on tablets.
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PictureHeader(
                              scene: article.scene,
                              tone: article.tone,
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            Semantics(
                              header: true,
                              child: Text(
                                article.title,
                                // Already large: at twice the size a long
                                // word would break in two.
                                textScaler: MediaQuery.textScalerOf(
                                  context,
                                ).clamp(maxScaleFactor: 1.6),
                                style: AppTextStyles.heading(
                                  fontSize: 30,
                                ).copyWith(color: context.inkColor),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              article.standfirst,
                              style: AppTextStyles.body(
                                fontSize: 17,
                                height: 1.45,
                              ).copyWith(color: context.mutedColor),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.md,
                              runSpacing: AppSpacing.xs,
                              children: [
                                _MetaItem(
                                  icon: AppIcons.clock,
                                  label: '${article.readMinutes} min',
                                  color: roles.ink,
                                ),
                                _MetaItem(
                                  icon: AppIcons.checkCircle,
                                  label: article.reviewedLabel,
                                  color: roles.ink,
                                ),
                              ],
                            ),
                            if (_sections.length >= 3) ...[
                              const SizedBox(height: AppSpacing.lg),
                              _Contents(
                                headings: _sections.keys.toList(),
                                onTap: _jumpTo,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                            if (lead.isNotEmpty)
                              _ArticleBody(blocks: lead, tone: roles.solid),
                            for (final (heading, blocks) in sections) ...[
                              _Section(
                                key: _sections[heading],
                                heading: heading,
                                blocks: blocks,
                                tone: roles.solid,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (article.sources.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.lg),
                              _SourcesSection(
                                sources: article.sources,
                                tone: roles.ink,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              'General information. It is not a diagnosis or a '
                              'substitute for a clinician who can examine you.',
                              style: AppTextStyles.footnote.copyWith(
                                color: context.mutedColor,
                              ),
                            ),
                            if (related.isNotEmpty) ...[
                              const SectionGap(large: true),
                              ArticleShelf(
                                title: 'Read next',
                                articles: related,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// What comes before the first heading, then each heading with its blocks.
  static (List<ArticleBlock>, List<(ArticleHeading, List<ArticleBlock>)>)
  _split(List<ArticleBlock> blocks) {
    final lead = <ArticleBlock>[];
    final sections = <(ArticleHeading, List<ArticleBlock>)>[];
    for (final block in blocks) {
      if (block is ArticleHeading) {
        sections.add((block, []));
      } else {
        (sections.isEmpty ? lead : sections.last.$2).add(block);
      }
    }
    return (lead, sections);
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          label,
          style: AppTextStyles.body(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ).copyWith(color: color),
        ),
      ),
    ],
  );
}

/// One heading and what it says, on a card of its own.
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.heading,
    required this.blocks,
    required this.tone,
  });

  final ArticleHeading heading;
  final List<ArticleBlock> blocks;
  final Color tone;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.xs,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            heading.text,
            style: AppTextStyles.heading(
              fontSize: 20,
            ).copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _ArticleBody(blocks: blocks, tone: tone),
      ],
    ),
  );
}

/// Typed offline content; callouts and lists remain distinct semantic blocks.
class _ArticleBody extends StatelessWidget {
  const _ArticleBody({required this.blocks, required this.tone});
  final List<ArticleBlock> blocks;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final base = AppTextStyles.body(
      fontSize: 16,
      height: 1.55,
    ).copyWith(color: context.inkColor);
    // Centres the bullet on the first line at any text size.
    final bulletTop =
        (MediaQuery.textScalerOf(context).scale(16) * 1.55 - 6) / 2;
    Widget rich(String text, {TextStyle? style}) => Text.rich(
      TextSpan(
        children: [
          for (final span in parseInlineSpans(text))
            TextSpan(
              text: span.text,
              style: (style ?? base).copyWith(
                fontWeight: span.emphasis ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final block in blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: switch (block) {
              // Headings open a section of their own.
              ArticleHeading() => const SizedBox.shrink(),
              ArticleParagraph(:final text) => rich(text),
              ArticleList(:final items) => Column(
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: bulletTop, right: 12),
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: tone,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Expanded(child: rich(item)),
                        ],
                      ),
                    ),
                ],
              ),
              ArticleCallout(:final text, :final kind) => _Callout(
                kind: kind,
                tone: tone,
                child: rich(text),
              ),
              ArticleSourceList(:final sources) => _SourcesSection(
                sources: sources,
                tone: tone,
              ),
            },
          ),
      ],
    );
  }
}

/// A note, an important point (usually when to get help), or a pull quote.
class _Callout extends StatelessWidget {
  const _Callout({required this.kind, required this.tone, required this.child});

  final ArticleCalloutKind kind;
  final Color tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (kind) {
      ArticleCalloutKind.note => ('Note', AppIcons.info, tone),
      ArticleCalloutKind.caution => (
        'Important',
        AppIcons.warning,
        context.isDark ? const Color(0xFFE7B77A) : AppColors.warning,
      ),
      ArticleCalloutKind.pullQuote => ('Remember', AppIcons.quote, tone),
    };
    return Semantics(
      container: true,
      child: GlassPanel(
        material: GlassMaterial.thin,
        borderRadius: BorderRadius.circular(AppRadii.card - 6),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        // Untinted glass with a coloured edge: a tinted fill turned the
        // amber "Important" callout into a solid block in dark mode, with its
        // label the same colour as the fill.
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 3,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 16, color: color),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            label,
                            style: AppTextStyles.body(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ).copyWith(color: color),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    child,
                    if (kind == ArticleCalloutKind.caution)
                      TextButton.icon(
                        onPressed: () => showGetHelpSheet(context),
                        icon: const AppSymbol('help_now', size: 28),
                        label: const Text('Get help'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The article's sections, to jump to.
class _Contents extends StatelessWidget {
  const _Contents({required this.headings, required this.onTap});

  final List<ArticleHeading> headings;
  final ValueChanged<ArticleHeading> onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'In this article',
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final heading in headings)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: ItemPill(
                label: heading.text,
                semanticLabel: 'Go to ${heading.text}',
                onTap: () => onTap(heading),
              ),
            ),
        ],
      ),
    ),
  );
}

// ─── Sources ─────────────────────────────────────────────────────────────────

class _SourcesSection extends StatelessWidget {
  const _SourcesSection({required this.sources, required this.tone});

  final List<ArticleSource> sources;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Sources (${sources.length})',
            style: AppTextStyles.heading(
              fontSize: 21,
            ).copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Tap one to open it in your browser.',
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.4,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: 12),
        for (final s in sources)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SourceRow(source: s, tone: tone),
          ),
      ],
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source, required this.tone});

  final ArticleSource source;
  final Color tone;

  Future<void> _open(BuildContext context, String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!ok && context.mounted) {
      showAppToast(
        context,
        message: 'Could not open the link. Check you are online.',
        kind: ToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (kindLabel, icon) = switch (source.type) {
      ArticleSourceType.guidance => ('Clinical guidance', AppIcons.shield),
      ArticleSourceType.research => ('Research', AppIcons.science),
      ArticleSourceType.news => ('News', AppIcons.article),
    };
    return Semantics(
      button: true,
      label: '$kindLabel: ${source.title}, ${source.attribution}',
      hint: 'Opens in your browser',
      // A source with a PDF keeps its own PDF button reachable.
      excludeSemantics: source.pdfUrl == null,
      child: AppCard(
        emphasis: CardEmphasis.outlined,
        onTap: () => _open(context, source.url),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 18, color: tone),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kindLabel.toUpperCase(),
                    style: AppTextStyles.body(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ).copyWith(color: context.mutedColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    source.title,
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    source.attribution,
                    style: AppTextStyles.body(
                      fontSize: 12,
                    ).copyWith(color: context.mutedColor),
                  ),
                  if (source.pdfUrl != null)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _open(context, source.pdfUrl!),
                      icon: const Icon(AppIcons.pdf, size: 16),
                      label: const Text('Open PDF'),
                    ),
                ],
              ),
            ),
            Icon(AppIcons.external, size: 16, color: context.subtleColor),
          ],
        ),
      ),
    );
  }
}
