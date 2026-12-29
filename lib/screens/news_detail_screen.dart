import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:html/parser.dart' as html;

import '../models/news_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class NewsDetailScreen extends StatelessWidget {
  final NewsModel news;

  const NewsDetailScreen({super.key, required this.news});

  List<String> _paragraphs() {
    final paragraphs = <String>[];
    for (final content in news.content) {
      final fragment = html.parseFragment(content);
      for (final element in fragment.querySelectorAll('script, style')) {
        element.remove();
      }
      final blocks = fragment.querySelectorAll('p, h1, h2, h3, h4, li');
      final texts = blocks.isEmpty
          ? [fragment.text ?? '']
          : blocks.map((element) => element.text).toList();
      for (final text in texts) {
        final cleaned = text.trim();
        if (cleaned.isNotEmpty && cleaned != news.description.trim()) {
          paragraphs.add(cleaned);
        }
      }
    }
    return paragraphs;
  }

  @override
  Widget build(BuildContext context) {
    final paragraphs = _paragraphs();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                    child: AspectRatio(
                      aspectRatio: 1.12,
                      child: news.image.isEmpty
                          ? const ColoredBox(color: Color(0xFFD6D6D6))
                          : Image.network(
                              news.image,
                              fit: BoxFit.cover,
                              cacheWidth: 1080,
                              errorBuilder: (context, error, stackTrace) =>
                                  const ColoredBox(color: Color(0xFFD6D6D6)),
                            ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(news.title, style: AppTypography.cardTitle),
                        const SizedBox(height: AppSpacing.xs),
                        Text(news.pubDate, style: AppTypography.secondary),
                        const SizedBox(height: AppSpacing.lg),
                        if (news.description.isNotEmpty) ...[
                          Text(news.description, style: AppTypography.body),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        for (final paragraph in paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: Text(paragraph, textAlign: TextAlign.justify, style: AppTypography.body),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontal,
                  vertical: AppSpacing.sm,
                ),
                child: Align(
                  alignment: Alignment.topLeft,
                  heightFactor: 1,
                  child: _circleButton(
                    Icons.chevron_left,
                    'Back',
                    () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, String label, VoidCallback onPressed) {
    return Material(
      color: Colors.white.withValues(alpha: 0.5),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        iconSize: AppSpacing.iconMD, // Controls the size of the icon itself (default is 24)
        padding: EdgeInsets.zero, // Removes default 8.0 padding
        constraints: const BoxConstraints(
          minWidth: 36,  // Controls the overall width of the circle
          minHeight: 36, // Controls the overall height of the circle
        ),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap, // Prevents invisible extra margin
        ),
        icon: Icon(icon, color: AppColors.primary),
      ),
    );
  }

}
