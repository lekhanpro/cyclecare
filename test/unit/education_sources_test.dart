import 'package:cyclecare/features/education/article_sources.dart';
import 'package:cyclecare/features/education/domain/article_block.dart';
import 'package:cyclecare/features/education/domain/core_articles.dart';
import 'package:cyclecare/features/education/domain/library_articles.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('article ids are unique', () {
    final ids = kArticles.map((a) => a.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('the library is the original 26 plus the December 2026 expansion', () {
    expect(kCoreArticles, hasLength(26));
    expect(kLibraryArticles.length, greaterThanOrEqualTo(19));
    expect(kArticles.length, kCoreArticles.length + kLibraryArticles.length);
    // The original ids survive so bookmarks and reading progress do too.
    for (final id in [
      'cycle-phases',
      'pcos',
      'real-world-cycles',
      'irregular-periods',
      'heavy-periods',
      'perimenopause',
      'contraception-basics',
      'fertility-awareness',
    ]) {
      expect(kArticles.map((a) => a.id), contains(id));
    }
  });

  test('every article has a source, a review date and real content', () {
    for (final article in kArticles) {
      final sources = kArticleSources[article.id];
      expect(sources, isNotNull, reason: '${article.id} has no sources');
      expect(sources, isNotEmpty, reason: '${article.id} has no sources');
      expect(
        sources!.any((s) => Uri.parse(s.url).scheme == 'https'),
        isTrue,
        reason: '${article.id} has no https source',
      );
      expect(article.reviewed.year, greaterThanOrEqualTo(2026),
          reason: article.id);
      expect(article.reviewedLabel, startsWith('Reviewed '));
      expect(article.blocks, isNotEmpty, reason: article.id);
      expect(
        article.blocks.whereType<ArticleParagraph>().isNotEmpty ||
            article.blocks.whereType<ArticleList>().isNotEmpty,
        isTrue,
        reason: '${article.id} has no body copy',
      );
      expect(article.standfirst.trim(), isNotEmpty, reason: article.id);
      expect(article.readMinutes, inInclusiveRange(1, 15), reason: article.id);
    }
  });

  test('every source list belongs to a real article', () {
    final ids = kArticles.map((a) => a.id).toSet();
    for (final key in kArticleSources.keys) {
      expect(ids, contains(key), reason: 'sources for unknown article $key');
    }
  });

  test('every attached source is in the bibliography', () {
    final known = kAllArticleSources.map((s) => s.url).toSet();
    for (final sources in kArticleSources.values) {
      for (final s in sources) {
        expect(known, contains(s.url), reason: s.title);
      }
    }
  });

  test('links are https, and PDFs only come from known hosts', () {
    for (final s in kAllArticleSources) {
      expect(Uri.parse(s.url).scheme, 'https', reason: s.url);
      if (s.pdfUrl != null) {
        final pdf = Uri.parse(s.pdfUrl!);
        expect(pdf.scheme, 'https');
        expect(pdf.host, 'pmc.ncbi.nlm.nih.gov', reason: s.pdfUrl);
        expect(pdf.path, endsWith('.pdf'));
      }
    }
  });

  test('research and news carry a year; guidance pages do not invent one',
      () {
    for (final s in kAllArticleSources) {
      if (s.type == ArticleSourceType.guidance) {
        expect(s.year, isNull, reason: s.title);
      } else {
        expect(s.year, isNotNull, reason: s.title);
      }
    }
  });

  test('the start-here articles exist', () {
    final ids = kArticles.map((a) => a.id).toSet();
    for (final id in kStartHereIds) {
      expect(ids, contains(id));
    }
  });

  test('content stays non-diagnostic and avoids dosing instructions', () {
    final banned = RegExp(
      r'\byou have (?:pcos|pmos|endometriosis|pmdd|adenomyosis)\b|'
      r'\btake \d+ ?mg\b',
      caseSensitive: false,
    );
    for (final article in kArticles) {
      expect(banned.hasMatch(article.body), isFalse, reason: article.id);
    }
  });
}
