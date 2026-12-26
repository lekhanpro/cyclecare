import 'package:flutter/foundation.dart';

import '../../../core/theme/app_tones.dart';
import '../../education/domain/article.dart';
import '../../education/domain/article_block.dart';
import '../../education/domain/article_library.dart';

/// The drawn pictures. Named for what is in them, so any screen can use one.
enum StoryArt {
  moon,
  petals,
  sprout,
  sun,
  bottle,
  cloud,
  tea,
  bowl,
  pillow,
  drops,
  hourglass,
  path,
  book,
  thermometer,
  breeze,
  candle,
  booties,
  nest,
  umbrella,
  calendar,
  heart,
  bell,
  pack,
  cups,
  journal,
  ring,
  report,
  hills,
}

/// A card that opens two to four short pages.
@immutable
class Story {
  const Story({
    required this.id,
    required this.title,
    required this.eyebrow,
    required this.tone,
    required this.art,
    required this.pages,
    this.context,
    this.articleId,
    this.route,
  });

  /// Stable for a day, so a card that was read stays marked.
  final String id;
  final String title;

  /// Why this card is here, above the title.
  final String eyebrow;

  /// A longer form of [eyebrow] for the reader.
  final String? context;
  final AppTone tone;
  final StoryArt art;
  final List<StoryPage> pages;

  /// Where the last page leads: an article of the library, or a page of the
  /// app. Null for neither.
  final String? articleId;
  final String? route;
}

/// One page: a heading and a few lines.
@immutable
class StoryPage {
  const StoryPage({
    required this.title,
    this.body = const [],
    this.points = const [],
    this.care = false,
  });

  final String title;
  final List<String> body;
  final List<String> points;

  /// When to get help. Set apart, and never left out of a story whose article
  /// has it.
  final bool care;

  Iterable<String> get lines => [...body, ...points];
}

final _number = RegExp(r'^\d+\.\s+');

String _plain(String text) => text.replaceAll('**', '');

/// The first [count] sentences of [text].
String firstSentences(String text, int count) {
  final sentences = _plain(text).split(RegExp(r'(?<=[.?!])\s+(?=[A-Z“"])'));
  return sentences.take(count).join(' ');
}

/// A page quoted from a reviewed article, so a story can never say something
/// the sourced text does not.
///
/// [heading] is the article's own section, or null for its opening. [points]
/// picks list items by place. Throws when the article no longer has them; a
/// test builds every story.
StoryPage articlePage(
  String articleId, {
  String? heading,
  String? title,
  int sentences = 2,
  List<int> points = const [],
}) {
  final article = articleById(articleId)!;
  final section = _section(article, heading);
  final paragraph = section.whereType<ArticleParagraph>().firstOrNull;
  final list = section.whereType<ArticleList>().firstOrNull;
  return StoryPage(
    title: title ?? heading?.replaceFirst(_number, '') ?? article.title,
    body: [
      if (sentences > 0 && paragraph != null)
        firstSentences(paragraph.text, sentences),
    ],
    points: [for (final i in points) _plain(list!.items[i])],
  );
}

/// The warnings an article carries, whole.
StoryPage? carePage(String articleId, {String title = 'When to get help'}) {
  final warnings = [
    for (final block in articleById(articleId)!.blocks)
      if (block case ArticleCallout(kind: ArticleCalloutKind.caution))
        _plain(block.text),
  ];
  return warnings.isEmpty
      ? null
      : StoryPage(title: title, body: warnings, care: true);
}

List<ArticleBlock> _section(Article article, String? heading) {
  final blocks = article.blocks;
  if (heading == null) {
    return blocks.takeWhile((b) => b is! ArticleHeading).toList();
  }
  final at = blocks.indexWhere((b) => b is ArticleHeading && b.text == heading);
  if (at < 0) throw StateError('${article.id} has no section "$heading"');
  return blocks.skip(at + 1).takeWhile((b) => b is! ArticleHeading).toList();
}

final _helpHeading = RegExp(
  '^(When to|When it may|See a doctor|Worth raising|Get help|Ask a doctor)',
);

/// Any article as a short story: its opening, its first section, and when to
/// get help if it says so.
List<StoryPage> articlePages(Article article) {
  final headings = [
    for (final block in article.blocks.whereType<ArticleHeading>()) block.text,
  ];
  StoryPage quote(String heading) {
    final section = _section(article, heading);
    final list = section.whereType<ArticleList>().firstOrNull;
    final first = section.firstOrNull;
    return articlePage(
      article.id,
      heading: heading,
      sentences: first is ArticleParagraph ? 2 : 0,
      points: [
        if (list != null)
          for (final (i, item) in list.items.indexed.take(4))
            if (item.length < 120) i,
      ],
    );
  }

  final opening = _section(article, null).whereType<ArticleParagraph>();
  final plain = [
    for (final heading in headings)
      if (!_helpHeading.hasMatch(heading)) heading,
  ];
  final help = headings.where(_helpHeading.hasMatch).firstOrNull;
  final pages = [
    StoryPage(
      title: article.title,
      body: [
        article.standfirst,
        if (opening.isNotEmpty) firstSentences(opening.first.text, 2),
      ],
    ),
    for (final heading in plain.take(help == null ? 2 : 1)) quote(heading),
    if (help != null) quote(help),
  ].where((page) => page.lines.isNotEmpty);
  return [...pages.take(3), ?carePage(article.id)];
}
