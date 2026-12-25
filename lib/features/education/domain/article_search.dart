import 'dart:math' as math;

import 'article.dart';
import 'article_block.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Library search
//
// One search for the Learn page and the offline assistant. It matches whole
// words, ignores filler words, knows the common other names for a topic and
// returns nothing when nothing fits. "Not found" is a real answer: a loosely
// related article after a health question can mislead.
// ─────────────────────────────────────────────────────────────────────────────

class ArticleHit {
  const ArticleHit(this.article, this.score, this.passage, this.heading);
  final Article article;
  final double score;

  /// The part of the article that matched best.
  final String passage;

  /// The section the passage sits under, if any.
  final String? heading;

  /// Lines the article marks as important. Shown with every excerpt, so an
  /// excerpt never drops the reason to get help.
  Iterable<String> get cautions => article.blocks
      .whereType<ArticleCallout>()
      .where((c) => c.kind == ArticleCalloutKind.caution)
      .map((c) => c.text)
      .where((text) => text != passage);
}

const _stopWords = {
  'a', 'about', 'after', 'again', 'all', 'also', 'always', 'am', 'an', 'and', //
  'any', 'are', 'as', 'ask', 'at', 'be', 'been', 'before', 'being', 'but',
  'by', 'can', 'cannot', 'cant', 'cause', 'could', 'day', 'did', 'do', 'does',
  'doing', 'dont', 'during', 'ever', 'feel', 'for', 'from', 'get', 'getting',
  'give', 'go', 'going', 'good', 'had', 'happen', 'has', 'have', 'having',
  'help', 'how', 'i', 'if', 'im', 'in', 'into', 'is', 'it', 'its', 'ive',
  'just', 'know', 'like', 'make', 'many', 'me', 'mean', 'more', 'much', 'my',
  'need', 'no', 'normal', 'not', 'now', 'of', 'on', 'or', 'please', 'really',
  'right', 'should', 'so', 'some', 'tell', 'that', 'the', 'their', 'them',
  'then', 'there', 'they', 'thing', 'this', 'to', 'too', 'very', 'want',
  'was', 'what', 'whats', 'when', 'where', 'which', 'while', 'who', 'why',
  'will', 'with', 'work', 'would', 'you', 'your',
};

/// Other names for the library's own words. Phrases are replaced before the
/// text is split into words, longest first.
const _phrases = <String, String>{
  'morning after pill': 'emergency contraception',
  'morning after': 'emergency contraception',
  'plan b': 'emergency contraception',
  'birth control': 'contraception',
  'hot flash': 'hot flush',
  'egg white': 'mucus discharge',
  'mood swing': 'mood pms',
  'time of the month': 'period',
  'aunt flo': 'period',
  'throwing up': 'sick',
  'over exercise': 'exercise',
  'cycle sync': 'syncing',
  'first period': 'first starting period',
};

const _synonyms = <String, List<String>>{
  'pcos': ['pmos'],
  'polycystic': ['pmos'],
  'endo': ['endometriosis'],
  'tired': ['tiredness', 'energy'],
  'exhausted': ['tiredness', 'energy'],
  'fatigue': ['tiredness', 'energy'],
  'cramp': ['pain'],
  'ache': ['pain'],
  'workout': ['exercise'],
  'gym': ['exercise'],
  'train': ['exercise'],
  'diet': ['eating', 'food'],
  'food': ['eating'],
  'iud': ['coil'],
  'menstruation': ['period'],
  'menses': ['period'],
  'teen': ['school', 'first'],
  'teenager': ['school', 'first'],
  'hrt': ['menopause'],
  'flush': ['menopause'],
  'bbt': ['temperature'],
  'opk': ['ovulation', 'lh'],
  'late': ['missed'],
  'delayed': ['missed'],
  'miss': ['missed'],
  'clot': ['heavy'],
  'anaemia': ['iron'],
  'anemia': ['iron'],
  'migraine': ['headache'],
  'depressed': ['mood'],
  'depression': ['mood'],
  'std': ['sti'],
  'itch': ['discharge'],
  'conceive': ['fertile', 'pregnant'],
  'anxiety': ['anxious', 'stress'],
};

/// Words in [text], reduced to a simple common form.
List<String> searchWords(String text) => [
  for (final match in RegExp(
    r"[a-z0-9]+(?:'[a-z]+)?",
  ).allMatches(text.toLowerCase().replaceAll('’', "'")))
    _stem(match.group(0)!.replaceAll("'", '')),
];

String _stem(String word) {
  if (word.length > 4 && word.endsWith('ies')) {
    return '${word.substring(0, word.length - 3)}y';
  }
  if (word.length > 5 && word.endsWith('ing')) {
    return word.substring(0, word.length - 3);
  }
  if (word.length > 5 && RegExp(r'(sh|ch|x|ss)es$').hasMatch(word)) {
    return word.substring(0, word.length - 2);
  }
  if (word.length > 3 &&
      word.endsWith('s') &&
      !RegExp(r'(ss|us|is)$').hasMatch(word)) {
    return word.substring(0, word.length - 1);
  }
  return word;
}

final Set<String> _stemmedStopWords = {
  ..._stopWords,
  for (final word in _stopWords) _stem(word),
};

class _Index {
  _Index(this.article)
    : title = searchWords(article.title).toSet(),
      lead = {
        ...searchWords(article.standfirst),
        ...searchWords(article.category.label),
        for (final block in article.blocks.whereType<ArticleHeading>())
          ...searchWords(block.text),
      },
      body = searchWords(article.body).toSet();

  final Article article;
  final Set<String> title;
  final Set<String> lead;
  final Set<String> body;

  static final _cache = <String, _Index>{};
  factory _Index.of(Article article) => _cache[article.id] ??= _Index(article);

  double weight(String term, {bool prefix = false}) {
    bool inSet(Set<String> words) =>
        words.contains(term) ||
        (prefix && term.length > 1 && words.any((w) => w.startsWith(term)));
    if (inSet(title)) return 6;
    if (inSet(lead)) return 3;
    if (inSet(body)) return 1;
    return 0;
  }
}

/// Articles that answer [query], best first. Empty when nothing fits.
///
/// [typing] also matches the start of the last word, for search as you type.
List<ArticleHit> searchArticles(
  String query,
  List<Article> articles, {
  int limit = 3,
  bool typing = false,
}) {
  var text = query.toLowerCase().replaceAll('’', "'");
  for (final MapEntry(:key, :value) in _phrases.entries) {
    text = text.replaceAll(
      RegExp('\\b${RegExp.escape(key)}(e?s|ing)?\\b'),
      value,
    );
  }
  final all = searchWords(text);
  final terms = [
    for (final word in all.toSet())
      if (word.length > 1 && !_stemmedStopWords.contains(word)) word,
  ];
  if (terms.isEmpty) return const [];
  final last = typing && all.isNotEmpty ? all.last : null;
  final index = [for (final article in articles) _Index.of(article)];

  // Rare words say more about a question than common ones.
  double rarity(String term, bool prefix) {
    final seen = index.where((i) => i.weight(term, prefix: prefix) > 0).length;
    return seen == 0 ? 0 : 1 + math.log(index.length / seen);
  }

  final weights = {
    for (final term in terms) term: rarity(term, term == last),
    for (final term in terms)
      for (final other in _synonyms[term] ?? const <String>[])
        _stem(other): rarity(_stem(other), false),
  };

  final hits = <ArticleHit>[];
  for (final entry in index) {
    var score = 0.0, matched = 0, strongest = 0.0;
    for (final term in terms) {
      var best = entry.weight(term, prefix: term == last);
      var value = best * weights[term]!;
      for (final other in _synonyms[term] ?? const <String>[]) {
        final stem = _stem(other);
        final weight = entry.weight(stem) * 0.8;
        if (weight * weights[stem]! > value) {
          best = weight;
          value = weight * weights[stem]!;
        }
      }
      if (best > 0) matched++;
      if (best > strongest) strongest = best;
      score += value;
    }
    // At least half the words, and at least one of them in the title, summary
    // or a heading. Words that only appear in passing are not an answer.
    if (matched * 2 < terms.length || strongest < 2) continue;
    if (score < 4) continue;
    final (passage, heading) = _bestPassage(entry.article, weights.keys);
    hits.add(ArticleHit(entry.article, score, passage, heading));
  }
  hits.sort((a, b) => b.score.compareTo(a.score));
  if (hits.isEmpty) return const [];
  // Drop the tail: far weaker matches are noise beside a good one.
  final floor = hits.first.score * 0.45;
  return hits.where((h) => h.score >= floor).take(limit).toList();
}

(String, String?) _bestPassage(Article article, Iterable<String> terms) {
  String? heading, bestHeading;
  var best = article.standfirst, bestScore = -1;
  for (final block in article.blocks) {
    if (block is ArticleHeading) {
      heading = block.text;
      continue;
    }
    final words = {
      ...searchWords(block.plainText),
      ...searchWords(heading ?? ''),
    };
    final score = terms.where(words.contains).length;
    if (score > bestScore) {
      bestScore = score;
      bestHeading = heading;
      best = block is ArticleList
          ? block.items.map((item) => '- $item').join('\n')
          : block.plainText;
    }
  }
  return (best, bestHeading);
}

/// Articles closest to [article]: the hand-picked ones in [kRelatedArticles],
/// then the best matches for its title.
List<Article> relatedArticles(
  Article article,
  List<Article> articles, {
  int limit = 3,
}) {
  final byId = {for (final a in articles) a.id: a};
  return <Article>{
    for (final id in kRelatedArticles[article.id] ?? const <String>[])
      ?byId[id],
    for (final hit in searchArticles(article.title, articles, limit: 6))
      hit.article,
    ...articles.where((a) => a.category == article.category),
  }.where((a) => a.id != article.id).take(limit).toList();
}

const kRelatedArticles = <String, List<String>>{
  'cramps': ['endometriosis', 'adenomyosis', 'when-to-get-help'],
  'endometriosis': ['cramps', 'adenomyosis', 'ovulation-pain'],
  'adenomyosis': ['endometriosis', 'heavy-periods', 'fibroids'],
  'fibroids': ['heavy-periods', 'iron-energy', 'adenomyosis'],
  'heavy-periods': ['iron-energy', 'fibroids', 'normal-period'],
  'iron-energy': ['heavy-periods', 'eating-with-cycle', 'thyroid-cycle'],
  'pms-pmdd': ['sleep-cycle', 'stress-late', 'cycle-syncing'],
  'pcos': ['irregular-periods', 'missed-periods', 'thyroid-cycle'],
  'thyroid-cycle': ['irregular-periods', 'pcos', 'iron-energy'],
  'perimenopause': ['menopause-hrt', 'heavy-periods', 'sleep-cycle'],
  'menopause-hrt': ['perimenopause', 'sleep-cycle', 'heavy-periods'],
  'first-periods': [
    'first-three-years',
    'periods-at-school',
    'period-products',
  ],
  'first-three-years': ['first-periods', 'periods-at-school', 'cramps'],
  'periods-at-school': ['first-three-years', 'cramps', 'period-products'],
  'cycle-syncing': ['movement-cycle', 'sleep-cycle', 'cycle-phases'],
  'movement-cycle': ['cycle-syncing', 'missed-periods', 'cramps'],
  'cycle-headaches': [
    'contraception-basics',
    'when-to-get-help',
    'sleep-cycle',
  ],
  'missed-periods': ['pregnancy-tests', 'stress-late', 'irregular-periods'],
  'spotting': ['ovulation-pain', 'early-pregnancy', 'when-to-get-help'],
  'emergency-contraception': [
    'pregnancy-tests',
    'contraception-basics',
    'contraception-effectiveness',
  ],
  'early-pregnancy': ['pregnancy-tests', 'pregnancy-week-guide', 'spotting'],
  'sexual-health': [
    'discharge',
    'contraception-basics',
    'emergency-contraception',
  ],
  'after-birth': ['contraception-basics', 'missed-periods', 'pms-pmdd'],
};
