import 'package:flutter/material.dart';

import '../models/news_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum NewsCategory {
  all('All', ''),
  ipl('IPL', r'\bIPL\b'),
  womens("WOMEN'S", r"\b(women(?:'s|’s|s)?|wpl)\b"),
  fantasy('FANTASY', r'\bfantasy\b'),
  test('TEST', r'\btests?\b'),
  odi('ODI', r'\bodis?\b'),
  t20i('T20I', r'\bt20is?\b'),
  cricket('CRICKET', r'\bcricket\b');

  final String label;
  final String pattern;

  const NewsCategory(this.label, this.pattern);

  bool matches(NewsModel news) {
    if (this == NewsCategory.all) return true;
    return RegExp(
      pattern,
      caseSensitive: false,
    ).hasMatch('${news.title} ${news.description}');
  }
}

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
        horizontal: AppSpacing.screenHorizontal,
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
                selectedColor: AppColors.result,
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
