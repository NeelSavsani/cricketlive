import 'package:flutter/material.dart';

import '../models/news_category.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class NewsCategoryBadges extends StatelessWidget {
  final NewsCategory selected;
  final ValueChanged<NewsCategory> onSelected;

  const NewsCategoryBadges({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenEdges,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          for (final category in NewsCategory.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                label: Text(category.label),
                selected: selected == category,
                onSelected: (_) => onSelected(category),
                showCheckmark: false,
                selectedColor: AppColors.appPrimary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                labelStyle: AppTypography.chip.copyWith(
                  color: selected == category
                      ? Colors.white
                      : AppColors.secondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
