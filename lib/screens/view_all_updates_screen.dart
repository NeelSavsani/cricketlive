import 'dart:async';

import 'package:flutter/material.dart';

import '../models/news_category.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/news_category_badges.dart';
import '../widgets/news_list.dart';

class ViewAllUpdatesScreen extends StatefulWidget {
  const ViewAllUpdatesScreen({super.key});

  @override
  State<ViewAllUpdatesScreen> createState() => _ViewAllUpdatesScreenState();
}

class _ViewAllUpdatesScreenState extends State<ViewAllUpdatesScreen>
    with WidgetsBindingObserver {
  NewsFeed _feed = (news: const [], isLoading: true, hasError: false);
  Timer? _timer;
  bool _refreshing = false;
  NewsCategory _category = NewsCategory.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshNews();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
          _refreshNews();
        }
      },
    );
  }

  Future<void> _refreshNews() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final news = await ApiService().fetchNews();
      if (!mounted) return;
      setState(() => _feed = (news: news, isLoading: false, hasError: false));
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _feed = (news: _feed.news, isLoading: false, hasError: true),
      );
      debugPrint('Unable to refresh updates: $error');
    } finally {
      _refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshNews();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredFeed = (
      news: _feed.news.where(_category.matches).toList(),
      isLoading: _feed.isLoading,
      hasError: _feed.hasError,
    );
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        leadingWidth: 55,
        titleSpacing: 0,
        title: const Text('Updates', style: AppTypography.screenTitle),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: AppColors.primary,
      ),
      body: Column(
        children: [
          NewsCategoryBadges(
            selected: _category,
            onSelected: (category) => setState(() => _category = category),
          ),
          Expanded(
            child: NewsList(
              feed: filteredFeed,
              onRefresh: _refreshNews,
              showCategoryBadges: true,
            ),
          ),
        ],
      ),
    );
  }
}
