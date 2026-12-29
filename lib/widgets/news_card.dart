import 'package:flutter/material.dart';

import '../models/news_category.dart';
import '../models/news_model.dart';
import '../screens/news_detail_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class NewsCard extends StatelessWidget {
  final NewsModel news;
  final bool showCategoryBadge;

  const NewsCard({
    super.key,
    required this.news,
    this.showCategoryBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget imagePlaceholder() => const ColoredBox(
      color: Color(0xFFD6D6D6),
      child: Center(
        child: Icon(Icons.image_outlined, color: AppColors.secondary),
      ),
    );

    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => NewsDetailScreen(news: news),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
        padding: AppSpacing.cardInsets,
        constraints: const BoxConstraints(minHeight: 100),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSM),
              child: SizedBox(
                width: 100,
                height: 100,
                child: news.image.isEmpty
                    ? imagePlaceholder()
                    : Image.network(
                        news.image,
                        fit: BoxFit.cover,
                        cacheWidth: 256,
                        cacheHeight: 256,
                        errorBuilder: (context, error, stackTrace) =>
                            imagePlaceholder(),
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showCategoryBadge) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs / 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.appPrimary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
                      ),
                      child: Text(
                        NewsCategory.forArticle(news).articleLabel.toUpperCase(),
                        style: AppTypography.chip.copyWith(
                          color: AppColors.appPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Text(
                    news.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.cardTitle,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    news.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.secondary,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'CricketLive',
                    style: AppTypography.secondaryMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
