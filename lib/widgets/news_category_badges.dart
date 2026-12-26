import 'package:flutter/material.dart';

import '../models/news_category.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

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
        horizontal: AppSpacing.screenHorizontal-8,
        vertical: 8,
      ),
      child: Row(
        children: [
          for (final category in NewsCategory.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(category.label),
                selected: selected == category,
                onSelected: (_) => onSelected(category),
                showCheckmark: false,
                selectedColor: AppColors.appPrimary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                labelStyle: TextStyle(
                  color: selected == category
                      ? Colors.white
                      : AppColors.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
