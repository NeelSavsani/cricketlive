import 'news_model.dart';

enum NewsCategory {
  all('All'),
  ipl('IPL'),
  womens("WOMEN'S"),
  fantasy('FANTASY'),
  test('TEST'),
  odi('ODI'),
  t20i('T20I'),
  cricket('CRICKET');

  final String label;
  const NewsCategory(this.label);

  String get articleLabel => switch (this) {
    NewsCategory.womens => "Women's",
    NewsCategory.cricket => 'Cricket',
    _ => label,
  };

  static NewsCategory forArticle(NewsModel news) =>
      _fromText(news.title) ??
      _fromText(news.description) ??
      NewsCategory.cricket;

  static NewsCategory? _fromText(String text) {
    final value = text.toUpperCase();
    if (value.contains('IPL')) return NewsCategory.ipl;
    if (value.contains('WPL') || value.contains('WOMEN')) {
      return NewsCategory.womens;
    }
    if (value.contains('FANTASY') ||
        value.contains('DREAM11') ||
        value.contains('CAPTAIN')) {
      return NewsCategory.fantasy;
    }
    if (value.contains('TEST MATCH') ||
        (value.contains('TEST') && !value.contains('LATEST'))) {
      return NewsCategory.test;
    }
    if (value.contains(' ODI')) return NewsCategory.odi;
    if (value.contains('T20I') || value.contains('T20 WORLD')) {
      return NewsCategory.t20i;
    }
    return null;
  }

  bool matches(NewsModel news) =>
      this == NewsCategory.all || forArticle(news) == this;
}
