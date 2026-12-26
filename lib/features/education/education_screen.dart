import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../health/presentation/get_help_sheet.dart';
import 'application/article_picks_provider.dart';
import 'application/education_controller.dart';
import 'article_sources.dart';
import 'domain/article.dart';
import 'domain/article_block.dart';
import 'domain/article_library.dart';
import 'domain/article_picks.dart';
import 'domain/article_search.dart';

export 'domain/article.dart';
export 'domain/article_library.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The library
//
// Every article is checked against the sources listed under it. Search comes
// first, then up to three articles picked from what was logged, then the
// whole library by category.
// ─────────────────────────────────────────────────────────────────────────────

/// The articles a first visit is pointed to, in order.
const List<String> kStartHereIds = [
  'when-to-get-help',
  'normal-period',
  'predictions-are-ranges',
  'cycle-phases',
];

/// Number of distinct sources behind the library.
int get kLibrarySourceCount => {
  for (final sources in kArticleSources.values)
    for (final source in sources) source.url,
}.length;

// ─── Library screen ──────────────────────────────────────────────────────────

class EducationScreen extends ConsumerStatefulWidget {
  const EducationScreen({super.key});

  @override
  ConsumerState<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends ConsumerState<EducationScreen> {
  final _searchController = TextEditingController();

  String _query = '';
  ArticleCategory? _category;
  bool _savedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _filtered =>
      _query.trim().isNotEmpty || _category != null || _savedOnly;

  List<Article> _visible(List<String> bookmarks) {
    final pool = [
      for (final article in kArticles)
        if ((_category == null || article.category == _category) &&
            (!_savedOnly || bookmarks.contains(article.id)))
          article,
    ];
    final needle = _query.trim();
    if (needle.isEmpty) return pool;
    final ranked = searchArticles(
      needle,
      pool,
      limit: pool.length,
      typing: true,
    );
    if (ranked.isNotEmpty) return [for (final hit in ranked) hit.article];
    // A single letter or an exact phrase the ranking ignores.
    return pool.where((a) => a.matches(needle.toLowerCase())).toList();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _category = null;
      _savedOnly = false;
    });
  }

  void _open(Article article) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleReaderScreen(article: article),
      ),
    );
  }

  void _toggleBookmark(Article article) {
    final added = ref
        .read(educationBookmarksProvider.notifier)
        .toggle(article.id);
    showAppToast(
      context,
      message: added
          ? 'Saved to your bookmarks'
          : 'Removed from your bookmarks',
      kind: added ? ToastKind.success : ToastKind.info,
    );
  }

  Widget _card(Article article, List<String> bookmarks, List<String> read) =>
      _ArticleCard(
        article: article,
        bookmarked: bookmarks.contains(article.id),
        read: read.contains(article.id),
        onTap: () => _open(article),
        onBookmark: () => _toggleBookmark(article),
      );

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(educationBookmarksProvider);
    final read = ref.watch(educationProgressProvider);
    final visible = _visible(bookmarks);
    final filtered = _filtered;

    final children = <Widget>[
      _LibraryIntro(
        total: kArticles.length,
        readCount: read.where((id) => kArticles.any((a) => a.id == id)).length,
        sourceCount: kLibrarySourceCount,
      ),
      const SizedBox(height: AppSpacing.lg),
      _SearchField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
      ),
      const SizedBox(height: AppSpacing.md),
    ];

    if (visible.isEmpty) {
      final emptySaved = _savedOnly && bookmarks.isEmpty;
      children.add(
        EmptyState(
          icon: emptySaved ? AppIcons.bookmark : AppIcons.search,
          title: emptySaved ? 'Nothing saved yet' : 'No articles match',
          message: emptySaved
              ? 'Tap the bookmark on any article and it will wait for you '
                    'here, even after you close the app.'
              : 'Try a shorter search, a different category, or clear the '
                    'filters to see all ${kArticles.length} articles.',
          actionLabel: 'Clear filters',
          onAction: _clearFilters,
        ),
      );
    } else if (filtered) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Semantics(
            liveRegion: true,
            child: Text(
              '${visible.length} of ${kArticles.length} articles',
              style: AppTextStyles.body(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.mutedColor),
            ),
          ),
        ),
      );
      for (final article in visible) {
        children
          ..add(_card(article, bookmarks, read))
          ..add(const SizedBox(height: AppSpacing.md));
      }
    } else {
      final startHere = [
        for (final id in kStartHereIds)
          ...kArticles.where((article) => article.id == id),
      ];
      final picks = ref.watch(articlePicksProvider);
      if (picks.isNotEmpty) {
        children
          ..add(const ListSectionLabel(label: 'For you today', topSpacing: 8))
          ..add(_Picks(picks: picks, onOpen: _open));
      }
      children
        ..add(const ListSectionLabel(label: 'Start here', topSpacing: 8))
        ..add(_StartHereRow(articles: startHere, onOpen: _open));
      for (final category in ArticleCategory.values) {
        final inCategory = visible
            .where((article) => article.category == category)
            .toList();
        if (inCategory.isEmpty) continue;
        children.add(
          ListSectionLabel(
            label: category.label,
            action: Text(
              '${inCategory.length}',
              style: AppTextStyles.body(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.mutedColor),
            ),
          ),
        );
        for (final article in inCategory) {
          children
            ..add(_card(article, bookmarks, read))
            ..add(const SizedBox(height: AppSpacing.md));
        }
      }
    }

    children.add(
      const Padding(
        padding: EdgeInsets.only(top: AppSpacing.lg),
        child: InfoBanner(
          icon: AppIcons.medicalInfo,
          title: 'Educational, not medical advice',
          message:
              'These articles explain how things generally work and when '
              'to get help. They cannot assess your body. Bring anything that '
              'worries you to a clinician.',
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: const Text('Learn'),
        actions: [
          if (filtered)
            IconButton(
              onPressed: _clearFilters,
              icon: const Icon(AppIcons.filterOff),
              tooltip: 'Clear filters',
            ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
          return Column(
            children: [
              // Intrinsic height, so the chips grow with large text
              // instead of being clipped by a fixed strip.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 8),
                child: Row(
                  children: [
                    SelectableChip(
                      label: 'All',
                      icon: AppIcons.library,
                      selected: _category == null && !_savedOnly,
                      onSelected: (_) => setState(() {
                        _category = null;
                        _savedOnly = false;
                      }),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: AppSpacing.sm),
                      child: SelectableChip(
                        label: bookmarks.isEmpty
                            ? 'Saved'
                            : 'Saved ${bookmarks.length}',
                        icon: AppIcons.bookmarkFilled,
                        selected: _savedOnly,
                        onSelected: (value) =>
                            setState(() => _savedOnly = value),
                      ),
                    ),
                    for (final category in ArticleCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(left: AppSpacing.sm),
                        child: SelectableChip(
                          label: category.label,
                          icon: category.icon,
                          accent: category.tone(context),
                          selected: _category == category,
                          onSelected: (selected) => setState(
                            () => _category = selected ? category : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    AppSpacing.sm,
                    gutter,
                    AppSpacing.xxxl + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    for (final child in children)
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: AppLayout.maxContentWidth,
                          ),
                          child: SizedBox(width: double.infinity, child: child),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Library pieces ──────────────────────────────────────────────────────────

class _LibraryIntro extends StatelessWidget {
  const _LibraryIntro({
    required this.total,
    required this.readCount,
    required this.sourceCount,
  });

  final int total;
  final int readCount;
  final int sourceCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Clear answers, with sources.',
          style: AppTextStyles.heading(
            fontSize: 28,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '$total articles checked against $sourceCount sources from the NHS, '
          'NICE and peer-reviewed research. '
          '${readCount == 0 ? 'Start anywhere.' : '$readCount read so far.'}',
          style: AppTextStyles.body(
            fontSize: 14,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Icon(AppIcons.checkCircle, size: 14, color: context.accent.text),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                'Library reviewed December 2026',
                style: AppTextStyles.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.accent.text),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      material: GlassMaterial.thin,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      padding: EdgeInsets.zero,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: AppTextStyles.body(
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ).copyWith(color: context.inkColor),
        decoration: InputDecoration(
          filled: false,
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          hintText: 'Search cramps, iron, ovulation…',
          hintStyle: AppTextStyles.body(
            fontSize: 15,
          ).copyWith(color: context.subtleColor),
          prefixIcon: Icon(
            AppIcons.search,
            size: 20,
            color: context.mutedColor,
          ),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: Icon(AppIcons.close, size: 18, color: context.mutedColor),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Suggested articles, each with the reason it is there.
class _Picks extends StatelessWidget {
  const _Picks({required this.picks, required this.onOpen});

  final List<ArticlePick> picks;
  final ValueChanged<Article> onOpen;

  @override
  Widget build(BuildContext context) => GlassGroup(
    padding: EdgeInsets.zero,
    dividerInset: 72,
    children: [
      for (final pick in picks)
        ListRow(
          icon: pick.article.icon,
          title: pick.article.title,
          subtitle: pick.reason,
          showDivider: false,
          showChevron: true,
          onTap: () => onOpen(pick.article),
        ),
    ],
  );
}

/// Four short, foundational reads as a horizontal row of glass cards.
class _StartHereRow extends StatelessWidget {
  const _StartHereRow({required this.articles, required this.onOpen});

  final List<Article> articles;
  final ValueChanged<Article> onOpen;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Large text gets a vertical stack instead of a cramped carousel.
    if (scale > 1.4) {
      return Column(
        children: [
          for (final article in articles)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _StartHereCard(
                article: article,
                onTap: () => onOpen(article),
              ),
            ),
        ],
      );
    }
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: articles.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, index) => SizedBox(
          width: 220,
          child: _StartHereCard(
            article: articles[index],
            onTap: () => onOpen(articles[index]),
          ),
        ),
      ),
    );
  }
}

class _StartHereCard extends StatelessWidget {
  const _StartHereCard({required this.article, required this.onTap});

  final Article article;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = article.category.tone(context);
    return Semantics(
      button: true,
      label:
          '${article.title}. ${article.standfirst}. '
          '${article.readMinutes} minute read.',
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _IconTile(icon: article.icon, tone: tone, size: 38),
            const SizedBox(height: AppSpacing.md),
            Text(
              article.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ).copyWith(color: context.inkColor),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${article.readMinutes} min read',
              style: AppTextStyles.body(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ).copyWith(color: article.category.inkTone(context)),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.tone, this.size = 44});

  final IconData icon;
  final Color tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: context.isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.48, color: tone),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.bookmarked,
    required this.read,
    required this.onTap,
    required this.onBookmark,
  });

  final Article article;
  final bool bookmarked;
  final bool read;
  final VoidCallback onTap;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    final tone = article.category.tone(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconTile(icon: article.icon, tone: tone),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  article.title,
                  style: AppTextStyles.body(
                    fontSize: 15.5,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ).copyWith(color: context.inkColor),
                ),
                const SizedBox(height: 3),
                Text(
                  article.standfirst,
                  maxLines: MediaQuery.textScalerOf(context).scale(14) > 20
                      ? 3
                      : 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body(
                    fontSize: 13,
                    height: 1.35,
                  ).copyWith(color: context.mutedColor),
                ),
                const SizedBox(height: 6),
                _MetaRow(article: article, read: read),
              ],
            ),
          ),
          _BookmarkButton(
            bookmarked: bookmarked,
            onTap: onBookmark,
            tone: tone,
          ),
        ],
      ),
    );
  }
}

/// Reading time, source count and a read tick.
class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.article, required this.read});

  final Article article;
  final bool read;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.body(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.subtleColor);
    final sources = article.sources.length;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _MetaItem(
          icon: AppIcons.clock,
          label: '${article.readMinutes} min',
          style: style,
        ),
        _MetaItem(
          icon: AppIcons.library,
          label: '$sources ${sources == 1 ? 'source' : 'sources'}',
          style: style,
        ),
        if (read)
          _MetaItem(
            icon: AppIcons.checkCircle,
            label: 'Read',
            style: style.copyWith(color: AppColors.success),
          ),
      ],
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.label,
    required this.style,
  });

  final IconData icon;
  final String label;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: style.color),
        const SizedBox(width: 3),
        Flexible(child: Text(label, style: style)),
      ],
    );
  }
}

class _BookmarkButton extends StatelessWidget {
  const _BookmarkButton({
    required this.bookmarked,
    required this.onTap,
    required this.tone,
  });

  final bool bookmarked;
  final VoidCallback onTap;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return Pressable(
      onTap: onTap,
      scale: 0.86,
      semanticLabel: bookmarked ? 'Remove bookmark' : 'Save article',
      excludeChildSemantics: true,
      child: Padding(
        // Padding rather than a smaller icon: the tap target stays comfortable
        // while the glyph stays quiet next to the title.
        padding: const EdgeInsets.all(8),
        child: AnimatedSwitcher(
          duration: motion(AppDurations.micro),
          switchInCurve: AppCurves.out,
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Icon(
            bookmarked ? AppIcons.bookmarkFilled : AppIcons.bookmark,
            key: ValueKey<bool>(bookmarked),
            size: 21,
            color: bookmarked ? tone : context.subtleColor,
          ),
        ),
      ),
    );
  }
}

// ─── Article screen ──────────────────────────────────────────────────────────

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

  void _toggleBookmark() {
    final added = ref
        .read(educationBookmarksProvider.notifier)
        .toggle(widget.article.id);
    showAppToast(
      context,
      message: added
          ? 'Saved to your bookmarks'
          : 'Removed from your bookmarks',
      kind: added ? ToastKind.success : ToastKind.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = widget.article;
    final tone = article.category.tone(context);
    final ink = article.category.inkTone(context);
    final bookmarked = ref
        .watch(educationBookmarksProvider)
        .contains(article.id);

    final related = relatedArticles(article, kArticles);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(article.category.label),
        actions: [
          IconButton(
            onPressed: _toggleBookmark,
            tooltip: bookmarked ? 'Remove bookmark' : 'Save article',
            icon: Icon(
              bookmarked ? AppIcons.bookmarkFilled : AppIcons.bookmark,
              color: bookmarked ? tone : context.mutedColor,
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
                    color: tone,
                    backgroundColor: Colors.transparent,
                  ),
                ),
              ),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      AppSpacing.xs,
                      gutter,
                      AppSpacing.huge + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          // A comfortable reading measure on tablets.
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Reveal(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _IconTile(
                                    icon: article.icon,
                                    tone: tone,
                                    size: 64,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Reveal(
                                index: 1,
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    article.title,
                                    style: AppTextStyles.heading(
                                      fontSize: 30,
                                    ).copyWith(color: context.inkColor),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Reveal(
                                index: 2,
                                child: Text(
                                  article.standfirst,
                                  style: AppTextStyles.body(
                                    fontSize: 16,
                                    height: 1.45,
                                    fontWeight: FontWeight.w500,
                                  ).copyWith(color: context.mutedColor),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Reveal(
                                index: 2,
                                child: Wrap(
                                  spacing: AppSpacing.md,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    _MetaItem(
                                      icon: AppIcons.clock,
                                      label: '${article.readMinutes} min read',
                                      style: _readerMeta(context, ink),
                                    ),
                                    _MetaItem(
                                      icon: AppIcons.checkCircle,
                                      label: article.reviewedLabel,
                                      style: _readerMeta(context, ink),
                                    ),
                                    _MetaItem(
                                      icon: AppIcons.cloudOff,
                                      label: 'Readable offline',
                                      style: _readerMeta(
                                        context,
                                        context.mutedColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 20,
                                ),
                                child: Divider(
                                  height: AppStrokes.hairline,
                                  thickness: AppStrokes.hairline,
                                  color: context.lineColor,
                                ),
                              ),
                              if (_sections.length >= 3) ...[
                                _Contents(
                                  headings: _sections.keys.toList(),
                                  onTap: _jumpTo,
                                ),
                                const SizedBox(height: AppSpacing.lg),
                              ],
                              Reveal(
                                index: 3,
                                child: _ArticleBody(
                                  blocks: article.blocks,
                                  tone: tone,
                                  sections: _sections,
                                ),
                              ),
                              if (article.sources.isNotEmpty) ...[
                                const SizedBox(height: 24),
                                _SourcesSection(
                                  sources: article.sources,
                                  tone: tone,
                                ),
                              ],
                              const SizedBox(height: 24),
                              const InfoBanner(
                                icon: AppIcons.medicalInfo,
                                title: 'Educational information only',
                                message:
                                    'This article describes how things generally '
                                    'work. It is not a diagnosis, a treatment plan, or a '
                                    'substitute for a clinician who can examine you.',
                                tone: AppColors.info,
                              ),
                              const SizedBox(height: 16),
                              PrimaryButton(
                                label: bookmarked
                                    ? 'Saved to bookmarks'
                                    : 'Save for later',
                                icon: bookmarked
                                    ? AppIcons.bookmarkFilled
                                    : AppIcons.bookmark,
                                outlined: true,
                                onPressed: _toggleBookmark,
                              ),
                              if (related.isNotEmpty) ...[
                                const SizedBox(height: 30),
                                const SectionHeader(
                                  title: 'Read next',
                                  padding: EdgeInsets.only(bottom: 12),
                                ),
                                for (final other in related)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: ActionTile(
                                      icon: other.icon,
                                      title: other.title,
                                      subtitle: '${other.readMinutes} min read',
                                      accent: tone,
                                      onTap: () =>
                                          Navigator.of(context).pushReplacement(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  ArticleReaderScreen(
                                                    article: other,
                                                  ),
                                            ),
                                          ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

TextStyle _readerMeta(BuildContext context, Color color) => AppTextStyles.body(
  fontSize: 12.5,
  fontWeight: FontWeight.w600,
).copyWith(color: color);

/// Typed offline content; callouts and lists remain distinct semantic blocks.
class _ArticleBody extends StatelessWidget {
  const _ArticleBody({
    required this.blocks,
    required this.tone,
    this.sections = const {},
  });
  final List<ArticleBlock> blocks;
  final Color tone;
  final Map<ArticleHeading, GlobalKey> sections;

  @override
  Widget build(BuildContext context) {
    final base = AppTextStyles.body(
      fontSize: 16,
      height: 1.65,
    ).copyWith(color: context.inkColor);
    // Centres the bullet on the first line at any text size.
    final bulletTop =
        (MediaQuery.textScalerOf(context).scale(16) * 1.65 - 6) / 2;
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
            padding: EdgeInsets.only(
              bottom: block is ArticleHeading ? 8 : 16,
              top: block is ArticleHeading ? 14 : 0,
            ),
            child: switch (block) {
              ArticleHeading(:final text) => Semantics(
                key: sections[block],
                header: true,
                child: Text(
                  text,
                  style: AppTextStyles.heading(
                    fontSize: 21,
                  ).copyWith(color: context.inkColor),
                ),
              ),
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
                        icon: const Icon(AppIcons.help, size: 18),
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

/// The article's sections, as a list of jumps.
class _Contents extends StatelessWidget {
  const _Contents({required this.headings, required this.onTap});

  final List<ArticleHeading> headings;
  final ValueChanged<ArticleHeading> onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'In this article',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final heading in headings)
          Pressable(
            onTap: () => onTap(heading),
            scale: 0.99,
            semanticLabel: 'Go to ${heading.text}',
            excludeChildSemantics: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppLayout.minTouchTarget,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      heading.text,
                      style: AppTextStyles.body(
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: context.accent.text),
                    ),
                  ),
                  Icon(AppIcons.down, size: 16, color: context.mutedColor),
                ],
              ),
            ),
          ),
      ],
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
