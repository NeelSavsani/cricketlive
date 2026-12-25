import 'package:cricketlive/models/news_category.dart';
import 'package:cricketlive/models/news_model.dart';
import 'package:flutter_test/flutter_test.dart';

NewsModel article(String title, [String description = '']) => NewsModel(
  newsId: 1,
  title: title,
  description: description,
  image: '',
  pubDate: '',
  content: const [],
);

void main() {
  test('classifies titles in priority order', () {
    expect(NewsCategory.forArticle(article('IPL captain')), NewsCategory.ipl);
    expect(
      NewsCategory.forArticle(article('WPL fantasy')),
      NewsCategory.womens,
    );
    expect(
      NewsCategory.forArticle(article('Dream11 captain')),
      NewsCategory.fantasy,
    );
    expect(NewsCategory.forArticle(article('Test match')), NewsCategory.test);
    expect(
      NewsCategory.forArticle(article('ODI series')),
      NewsCategory.cricket,
    );
    expect(
      NewsCategory.forArticle(article('Next ODI series')),
      NewsCategory.odi,
    );
    expect(
      NewsCategory.forArticle(article('T20 World Cup')),
      NewsCategory.t20i,
    );
  });

  test('uses description as fallback and ignores latest for test', () {
    expect(
      NewsCategory.forArticle(article('Latest news')),
      NewsCategory.cricket,
    );
    expect(
      NewsCategory.forArticle(article('Latest news', 'WOMEN play')),
      NewsCategory.womens,
    );
    expect(
      NewsCategory.forArticle(article('IPL news', 'ODI series')),
      NewsCategory.ipl,
    );
    expect(NewsCategory.all.matches(article('Cricket news')), isTrue);
  });
}
