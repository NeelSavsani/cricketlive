import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:html/parser.dart' as html;

import '../models/news_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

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
                        Text(
                          news.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          news.pubDate,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (news.description.isNotEmpty) ...[
                          Text(
                            news.description,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.primary,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        for (final paragraph in paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(
                              paragraph,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.primary,
                                height: 1.5,
                              ),
                            ),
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
                  vertical: 8,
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
        iconSize: 20, // Controls the size of the icon itself (default is 24)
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
