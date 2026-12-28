import 'package:flutter/material.dart';

import '../models/news_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'news_card.dart';

typedef NewsFeed = ({List<NewsModel> news, bool isLoading, bool hasError});

class NewsList extends StatelessWidget {
  final NewsFeed feed;
  final Future<void> Function() onRefresh;
  final bool showCategoryBadges;

  const NewsList({
    super.key,
    required this.feed,
    required this.onRefresh,
    this.showCategoryBadges = false,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenEdges,
          AppSpacing.sm,
          AppSpacing.screenEdges,
          AppSpacing.listBottom,
        ),
        children: [
          if (feed.news.isEmpty)
            if (feed.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.appPrimary),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.huge),
                child: Center(
                  child: Text(
                    feed.hasError
                        ? 'Unable to load news. Pull to refresh.'
                        : 'No news available',
                    style: AppTypography.secondary,
                  ),
                ),
              )
          else
            for (final item in feed.news)
              NewsCard(news: item, showCategoryBadge: showCategoryBadges),
        ],
      ),
    );
  }
}
