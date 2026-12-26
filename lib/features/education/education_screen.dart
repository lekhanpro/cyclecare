import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../courses/presentation/fact_or_myth_card.dart';
import 'application/article_picks_provider.dart';
import 'application/education_controller.dart';
import 'application/library_rules.dart';
import 'article_sources.dart';
import 'domain/article.dart';
import 'domain/article_library.dart';
import 'domain/article_search.dart';
import 'presentation/article_art.dart';
import 'presentation/article_reader.dart';
import 'presentation/article_shelf.dart';
import 'presentation/course_shelf.dart';

export 'domain/article.dart';
export 'domain/article_library.dart';
export 'presentation/article_reader.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Learn
//
// Shelves to browse, one for each subject, and a list for a search or a chosen
// subject. A shelf anywhere in the app opens this page on its own subjects.
// Every article is checked against the sources listed under it.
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

/// The shelves, top to bottom. Two subjects with little in them share one.
const List<(String, Set<ArticleCategory>)> _shelves = [
  ('Cycle basics', {ArticleCategory.basics}),
  ('Symptoms', {ArticleCategory.symptoms}),
  ('Fertility', {ArticleCategory.fertility}),
  ('Conditions', {ArticleCategory.conditions}),
  ('Wellbeing', {ArticleCategory.wellbeing, ArticleCategory.nutrition}),
  (
    'Contraception',
    {ArticleCategory.contraception, ArticleCategory.sexualHealth},
  ),
  ('Life stages', {ArticleCategory.lifeStages}),
  ('Pregnancy', {ArticleCategory.pregnancy}),
];

class EducationScreen extends ConsumerStatefulWidget {
  const EducationScreen({
    super.key,
    this.title = 'Learn',
    this.categories = const {},
    this.search = false,
  });

  /// The name of the shelf it was opened from.
  final String title;

  /// The subjects it opens on. Empty for all of them.
  final Set<ArticleCategory> categories;

  /// Opens ready to type.
  final bool search;

  static Future<void> open(
    BuildContext context, {
    String title = 'Learn',
    Set<ArticleCategory> categories = const {},
    bool search = false,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          EducationScreen(title: title, categories: categories, search: search),
    ),
  );

  @override
  ConsumerState<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends ConsumerState<EducationScreen> {
  final _searchController = TextEditingController();

  String _query = '';
  late Set<ArticleCategory> _categories = widget.categories;
  bool _savedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _filtered =>
      _query.trim().isNotEmpty || _categories.isNotEmpty || _savedOnly;

  List<Article> _visible(List<String> bookmarks) {
    final needle = _query.trim();
    // A chosen subject lists what is offered; someone who types what they look
    // for still finds the rest.
    final offered = ref.read(articleOfferedProvider);
    final pool = [
      for (final article in kArticles)
        if ((_categories.isEmpty || _categories.contains(article.category)) &&
            (!_savedOnly || bookmarks.contains(article.id)) &&
            (_savedOnly || needle.isNotEmpty || offered(article)))
          article,
    ];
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
      _categories = const {};
      _savedOnly = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(educationBookmarksProvider);
    final offered = ref.watch(articleOfferedProvider);
    final sections = _filtered
        ? _results(_visible(bookmarks), bookmarks)
        : _browse(offered);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(title: Text(widget.title)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.maxContentWidth,
                    ),
                    child: _SearchField(
                      controller: _searchController,
                      autofocus: widget.search,
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                ),
              ),
              _SubjectRow(
                gutter: gutter,
                subjects: [
                  for (final category in ArticleCategory.values)
                    if (kArticles.any(
                      (a) => a.category == category && offered(a),
                    ))
                      category,
                ],
                selected: _categories,
                saved: _savedOnly,
                onAll: _filtered ? _clearFilters : null,
                onSaved: () => setState(() => _savedOnly = !_savedOnly),
                onSubject: (category) => setState(() {
                  final only =
                      _categories.length == 1 && _categories.contains(category);
                  _categories = only ? const {} : {category};
                }),
              ),
              Expanded(
                child: ListView.builder(
                  key: ValueKey(_filtered),
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    AppSpacing.sm,
                    gutter,
                    AppSpacing.xxxl + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: sections.length,
                  itemBuilder: (context, i) => Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppLayout.maxContentWidth,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: sections[i](context),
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

  /// Every subject, as shelves.
  List<WidgetBuilder> _browse(bool Function(Article) offered) {
    final afterLoss = ref.watch(afterLossProvider);
    final picks = ref.watch(articlePicksProvider);
    final fact = ref.watch(libraryFactProvider);
    final courses = ref.watch(libraryCoursesProvider);
    const gap = Padding(padding: EdgeInsets.only(bottom: AppSpacing.xl));
    return [
      if (picks.isNotEmpty) ...[
        (context) => PictureShelf(
          title: 'For you today',
          itemCount: picks.length,
          below: PickCard.captionHeight(context),
          itemBuilder: (_, i) => PickCard.article(picks[i]),
        ),
        (_) => gap,
      ],
      if (!afterLoss) ...[
        (_) => ArticleShelf(
          title: 'Start here',
          articles: [for (final id in kStartHereIds) ?articleById(id)],
        ),
        (_) => gap,
      ],
      if (fact != null) ...[(_) => FactOrMythCard(card: fact), (_) => gap],
      if (courses.isNotEmpty) ...[(_) => const CourseShelf(), (_) => gap],
      for (final (label, categories) in _shelves)
        if (_shelf(categories, offered) case final articles
            when articles.isNotEmpty) ...[
          (_) => ArticleShelf(
            title: label,
            articles: articles,
            onSeeAll: () => setState(() => _categories = categories),
          ),
          (_) => gap,
        ],
      (_) => const _LibraryNote(),
    ];
  }

  /// The articles of a shelf that may be offered now.
  List<Article> _shelf(
    Set<ArticleCategory> categories,
    bool Function(Article) offered,
  ) => [
    for (final article in kArticles)
      if (categories.contains(article.category) && offered(article)) article,
  ];

  /// What was searched for or chosen, as a list.
  List<WidgetBuilder> _results(List<Article> found, List<String> bookmarks) {
    if (found.isEmpty) {
      final emptySaved = _savedOnly && bookmarks.isEmpty;
      return [
        (_) => EmptyState(
          icon: emptySaved ? AppIcons.bookmark : AppIcons.search,
          title: emptySaved ? 'Nothing saved yet' : 'No articles match',
          message: emptySaved
              ? 'Tap the bookmark on an article to keep it here.'
              : 'Try a shorter word or another subject.',
          actionLabel: 'See all articles',
          onAction: _clearFilters,
        ),
      ];
    }
    return [
      (context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Semantics(
          liveRegion: true,
          child: Text(
            found.length == 1 ? '1 article' : '${found.length} articles',
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
        ),
      ),
      for (final article in found)
        (_) => Padding(
          key: ValueKey('article-${article.id}'),
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: _ArticleRow(article: article),
        ),
      (_) => const _LibraryNote(),
    ];
  }
}

// ─── Pieces ──────────────────────────────────────────────────────────────────

/// All, Saved and every subject, always in sight.
class _SubjectRow extends StatelessWidget {
  const _SubjectRow({
    required this.gutter,
    required this.subjects,
    required this.selected,
    required this.saved,
    required this.onAll,
    required this.onSaved,
    required this.onSubject,
  });

  final double gutter;
  final List<ArticleCategory> subjects;
  final Set<ArticleCategory> selected;
  final bool saved;
  final VoidCallback? onAll;
  final VoidCallback onSaved;
  final ValueChanged<ArticleCategory> onSubject;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.fromLTRB(gutter, AppSpacing.sm, gutter, AppSpacing.xs),
    child: Row(
      children: [
        ItemPill(
          label: 'All',
          symbol: 'library',
          selected: onAll == null,
          onTap: onAll ?? () {},
        ),
        const SizedBox(width: AppSpacing.sm),
        ItemPill(
          label: 'Saved',
          icon: AppIcons.bookmarkFilled,
          selected: saved,
          onTap: onSaved,
        ),
        // The ones it was opened on first, so they are seen to be chosen.
        for (final subject in [
          ...subjects.where(selected.contains),
          ...subjects.where((s) => !selected.contains(s)),
        ])
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
            child: ItemPill(
              key: ValueKey('subject-${subject.name}'),
              label: subject.label,
              symbol: subject.symbol,
              tone: subject.cardTone,
              selected: selected.contains(subject),
              onTap: () => onSubject(subject),
            ),
          ),
      ],
    ),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.autofocus,
  });

  final bool autofocus;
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
        autofocus: autofocus,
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
          hintText: 'Search articles',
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

/// One article in a list: its picture, its title and whether it is saved.
class _ArticleRow extends ConsumerWidget {
  const _ArticleRow({required this.article});
  final Article article;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(
      educationProgressProvider.select((ids) => ids.contains(article.id)),
    );
    final saved = ref.watch(
      educationBookmarksProvider.select((ids) => ids.contains(article.id)),
    );
    final roles = article.tone.of(context);
    return AppCard(
      onTap: () => openArticle(context, article),
      padding: const EdgeInsets.fromLTRB(14, 12, 2, 12),
      child: Row(
        children: [
          AppSymbol(article.symbol, size: 52),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  article.title,
                  style: AppTextStyles.body(
                    fontSize: 16,
                    height: 1.25,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (read) ...[
                      Icon(AppIcons.check, size: 14, color: roles.ink),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        read ? 'Read' : '${article.readMinutes} min',
                        style: AppTextStyles.footnote.copyWith(
                          color: read ? roles.ink : context.mutedColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _BookmarkButton(
            bookmarked: saved,
            tone: roles.ink,
            onTap: () => toggleBookmark(context, ref, article),
          ),
        ],
      ),
    );
  }
}

/// Where the words come from, once, at the end.
class _LibraryNote extends StatelessWidget {
  const _LibraryNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Text(
      'Checked against $kLibrarySourceCount sources, December 2026. '
      'General information, not medical advice.',
      textAlign: TextAlign.center,
      style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
    ),
  );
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
        padding: const EdgeInsets.all(12),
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
