import 'package:flutter/material.dart';

import '../models/news_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/news_card.dart';

class UpdatesScreen extends StatelessWidget {
  final List<NewsModel> news;
  final bool isLoading;
  final bool hasError;
  final Future<void> Function() onRefresh;

  const UpdatesScreen({
    super.key,
    required this.news,
    required this.isLoading,
    required this.hasError,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: 12,
        ),
        children: [
          if (news.isEmpty)
            if (isLoading)
              const Center(child: CircularProgressIndicator())
            else
              Text(
                hasError
                    ? 'Unable to load news. Pull to refresh.'
                    : 'No news available',
                style: const TextStyle(color: AppColors.secondary),
              )
          else
            for (final item in news) NewsCard(news: item),
        ],
      ),
    );
  }
}
