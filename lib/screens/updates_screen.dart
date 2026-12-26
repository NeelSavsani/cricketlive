import 'package:flutter/material.dart';

import '../widgets/news_list.dart';

// Content for the Updates destination in the bottom menu.
class UpdatesScreen extends StatelessWidget {
  final NewsFeed feed;
  final Future<void> Function() onRefresh;

  const UpdatesScreen({super.key, required this.feed, required this.onRefresh});

  @override
  Widget build(BuildContext context) =>
      NewsList(feed: feed, onRefresh: onRefresh);
}
