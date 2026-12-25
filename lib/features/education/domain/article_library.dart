import 'article.dart';
import 'core_articles.dart';
import 'library_articles.dart';

/// Every article: the original 26, then the library expansion.
final List<Article> kArticles = List.unmodifiable([
  ...kCoreArticles,
  ...kLibraryArticles,
]);

/// The article called [id], or null when the library has none.
Article? articleById(String id) {
  for (final article in kArticles) {
    if (article.id == id) return article;
  }
  return null;
}
