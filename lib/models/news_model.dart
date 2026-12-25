class NewsModel {
  final int newsId;
  final String title;
  final String description;
  final String image;
  final String pubDate;
  final List<String> content;

  const NewsModel({
    required this.newsId,
    required this.title,
    required this.description,
    required this.image,
    required this.pubDate,
    required this.content,
  });

  factory NewsModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['news_id'];
    final newsId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    if (newsId == null) {
      throw const FormatException('Invalid news_id');
    }

    final rawContent = json['content'];
    return NewsModel(
      newsId: newsId,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      pubDate: json['pub_date']?.toString() ?? '',
      content: rawContent is List
          ? rawContent.whereType<String>().toList()
          : const [],
    );
  }
}
