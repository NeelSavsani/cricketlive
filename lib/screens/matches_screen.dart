import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/app_header.dart';
import 'home_screen.dart';
import 'match_info_screen.dart';

class MatchesTabView extends StatefulWidget {
  final List liveMatches;
  final List allMatches;
  final bool isLoading;
  final bool hasError;
  final bool isActive;
  final Future<void> Function() onRefresh;

  const MatchesTabView({
    super.key,
    required this.liveMatches,
    required this.allMatches,
    required this.isLoading,
    required this.hasError,
    this.isActive = true,
    required this.onRefresh,
  });

  @override
  State<MatchesTabView> createState() => _MatchesTabViewState();
}

class _MatchesTabViewState extends State<MatchesTabView> {
  static const _matchCategories = ['All', 'ODI', 'T20', 'T10', 'TEST'];
  String _selectedUpcomingCategory = 'All';
  String _selectedRecentCategory = 'All';

  List? _upcomingMatchesData;
  bool _upcomingLoading = false;
  bool _upcomingError = false;
  Timer? _upcomingTimer;

  List? _recentMatchesData;
  bool _recentLoading = false;
  bool _recentError = false;
  Timer? _recentTimer;

  @override
  void initState() {
    super.initState();
    _ensureRefreshTimers();
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureRefreshTimers();
  }

  bool get _isRouteActive =>
      mounted && widget.isActive && (ModalRoute.of(context)?.isCurrent ?? true);

  void _ensureRefreshTimers() {
    if (_upcomingMatchesData == null && !_upcomingLoading) {
      _loadUpcomingMatches();
    }
    if (_recentMatchesData == null && !_recentLoading) {
      _loadRecentMatches();
    }
    // Large static lists (200-500 matches, ~380KB): poll every 30s so scrolling stays silky-smooth.
    _upcomingTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_isRouteActive) _loadUpcomingMatches();
      },
    );
    _recentTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_isRouteActive) _loadRecentMatches();
      },
    );
  }

  @override
  void dispose() {
    _upcomingTimer?.cancel();
    _recentTimer?.cancel();
    super.dispose();
  }

  String _listSignature(List list) {
    if (list.isEmpty) return '0';
    final first = list.first;
    final last = list.last;
    final fId = first is Map ? '${first['match_id']}:${first['match_status']}:${first['team_a_scores']}:${first['team_b_scores']}' : '';
    final lId = last is Map ? '${last['match_id']}:${last['match_status']}' : '';
    return '${list.length}|$fId|$lId';
  }

  Future<void> _loadUpcomingMatches() async {
    if (_upcomingLoading || !mounted) return;
    _upcomingLoading = true;
    try {
      final response = await ApiService().fetchUpcomingMatches();
      if (!mounted) return;
      final rawList = response['data'];
      final next = rawList is List ? rawList : const [];
      if (_upcomingMatchesData != null &&
          !_upcomingError &&
          _listSignature(_upcomingMatchesData!) == _listSignature(next)) {
        return;
      }
      setState(() {
        _upcomingMatchesData = next;
        _upcomingError = false;
      });
    } catch (error) {
      if (!mounted) return;
      if (_upcomingMatchesData == null) {
        setState(() => _upcomingError = true);
      }
      debugPrint('Unable to load upcoming matches: $error');
    } finally {
      _upcomingLoading = false;
    }
  }

  Future<void> _loadRecentMatches() async {
    if (_recentLoading || !mounted) return;
    _recentLoading = true;
    try {
      final response = await ApiService().fetchRecentMatches();
      if (!mounted) return;
      final rawList = response['data'];
      final next = rawList is List ? rawList : const [];
      if (_recentMatchesData != null &&
          !_recentError &&
          _listSignature(_recentMatchesData!) == _listSignature(next)) {
        return;
      }
      setState(() {
        _recentMatchesData = next;
        _recentError = false;
      });
    } catch (error) {
      if (!mounted) return;
      if (_recentMatchesData == null) {
        setState(() => _recentError = true);
      }
      debugPrint('Unable to load recent matches: $error');
    } finally {
      _recentLoading = false;
    }
  }

  List _filterByCategory(List matches, String category) {
    if (category == 'All') return matches;
    final target = category.toLowerCase();
    return matches.where((item) {
      if (item is! Map) return false;
      final type = (item['match_type'] ?? '').toString().toLowerCase();
      final matchLabel = (item['matchs'] ?? '').toString().toLowerCase();
      return type.contains(target) || matchLabel.contains(target);
    }).toList();
  }

  List _activeLiveMatches() {
    return widget.liveMatches.where((item) {
      if (item is! Map) return false;
      final status = (item['match_status'] ?? '').toString().toLowerCase();
      final dayStumps = (item['day_stumps'] ?? '').toString().trim();
      final hasStumps =
          status.contains('stumps') ||
          (dayStumps.isNotEmpty &&
              !const {
                '0',
                'false',
                'null',
                'none',
              }.contains(dayStumps.toLowerCase()));
      return status.contains('live') && !hasStumps;
    }).toList();
  }

  List<MapEntry<String, List<Map>>> _groupBySeries() {
    final grouped = <String, List<Map>>{};
    for (final item in widget.allMatches) {
      if (item is! Map) continue;
      final series = (item['series'] ?? '').toString().trim();
      if (series.isEmpty) continue;
      grouped.putIfAbsent(series, () => []).add(item);
    }
    return grouped.entries.toList();
  }

  @override
  Widget build(BuildContext context) {
    final activeLive = _activeLiveMatches();
    final upcoming = _upcomingMatchesData ?? const [];
    final filteredUpcoming = _filterByCategory(
      upcoming,
      _selectedUpcomingCategory,
    );
    final recent = _recentMatchesData ?? const [];
    final filteredRecent = _filterByCategory(recent, _selectedRecentCategory);
    final seriesGroups = _groupBySeries();

    if (widget.isLoading &&
        widget.liveMatches.isEmpty &&
        widget.allMatches.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.appPrimary),
      );
    }

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          AppTabHeader(
            tabs: [
              Tab(text: 'LIVE(${activeLive.length})'),
              const Tab(text: 'UPCOMING'),
              const Tab(text: 'FINISHED'),
              const Tab(text: 'SERIES'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildLiveList(activeLive),
                _buildCategorizedTab(
                  matches: filteredUpcoming,
                  selectedCategory: _selectedUpcomingCategory,
                  onCategorySelected: (category) =>
                      setState(() => _selectedUpcomingCategory = category),
                  isLoading: _upcomingMatchesData == null && !_upcomingError,
                  hasError: _upcomingError,
                  labelPrefix: 'upcoming',
                  onRefresh: _loadUpcomingMatches,
                ),
                _buildCategorizedTab(
                  matches: filteredRecent,
                  selectedCategory: _selectedRecentCategory,
                  onCategorySelected: (category) =>
                      setState(() => _selectedRecentCategory = category),
                  isLoading: _recentMatchesData == null && !_recentError,
                  hasError: _recentError,
                  labelPrefix: 'recent',
                  onRefresh: _loadRecentMatches,
                ),
                _buildSeriesList(seriesGroups),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorizedTab({
    required List matches,
    required String selectedCategory,
    required ValueChanged<String> onCategorySelected,
    required bool isLoading,
    required bool hasError,
    required String labelPrefix,
    required Future<void> Function() onRefresh,
  }) {
    final emptyText = selectedCategory == 'All'
        ? (hasError
              ? 'Unable to load $labelPrefix matches.'
              : 'No $labelPrefix matches available.')
        : 'No $labelPrefix $selectedCategory matches available.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenEdges,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              for (final category in _matchCategories)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: selectedCategory == category,
                    onSelected: (_) => onCategorySelected(category),
                    showCheckmark: false,
                    selectedColor: AppColors.appPrimary,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppColors.border),
                    labelStyle: AppTypography.chip.copyWith(
                      color: selectedCategory == category
                          ? Colors.white
                          : AppColors.secondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.appPrimary),
                )
              : hasError && matches.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(emptyText, style: AppTypography.secondary),
                      TextButton(
                        onPressed: onRefresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _buildStandardMatchList(
                  matches,
                  emptyText: emptyText,
                  topPadding: AppSpacing.xs,
                  onRefresh: onRefresh,
                ),
        ),
      ],
    );
  }

  Widget _buildLiveList(List matches) {
    if (matches.isEmpty) {
      return RefreshIndicator(
        color: AppColors.appPrimary,
        onRefresh: widget.onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(
                widget.hasError
                    ? 'Unable to load live matches.'
                    : 'No live matches right now.',
                style: const TextStyle(color: AppColors.secondary),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenEdges,
          AppSpacing.listTop,
          AppSpacing.screenEdges,
          AppSpacing.listBottom,
        ),
        itemCount: matches.length,
        itemBuilder: (context, index) {
          final item = matches[index];
          if (item is! Map) return const SizedBox.shrink();
          return MatchCard(
            match: Map<String, dynamic>.from(item),
            useLiveCardLayout: true,
          );
        },
      ),
    );
  }

  Widget _buildStandardMatchList(
    List matches, {
    required String emptyText,
    required Future<void> Function() onRefresh,
    double topPadding = 14,
  }) {
    if (matches.isEmpty) {
      return RefreshIndicator(
        color: AppColors.appPrimary,
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Center(
              child: Text(
                emptyText,
                style: const TextStyle(color: AppColors.secondary),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenEdges,
          topPadding,
          AppSpacing.screenEdges,
          AppSpacing.listBottom,
        ),
        itemCount: matches.length,
        itemBuilder: (context, index) {
          final item = matches[index];
          if (item is! Map) return const SizedBox.shrink();
          return MatchCard(match: Map<String, dynamic>.from(item));
        },
      ),
    );
  }

  Widget _buildSeriesList(List<MapEntry<String, List<Map>>> groups) {
    if (groups.isEmpty) {
      return RefreshIndicator(
        color: AppColors.appPrimary,
        onRefresh: widget.onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Center(
              child: Text(
                'No series available.',
                style: TextStyle(color: AppColors.secondary),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenEdges,
          AppSpacing.listTop,
          AppSpacing.screenEdges,
          AppSpacing.listBottom,
        ),
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final entry = groups[index];
          final count = entry.value.length;
          final firstMatch = entry.value.first;
          final seriesType = (firstMatch['series_type'] ?? '').toString().trim();
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.cardGap),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.border, width: 1),
              borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
            ),
            child: InkWell(
              onTap: () {
                final id = firstMatch['match_id']?.toString() ?? '';
                if (id.isEmpty) return;
                final status = (firstMatch['match_status'] ?? '')
                    .toString()
                    .toLowerCase();
                final isLive = status.contains('live');
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MatchInfoScreen(
                      matchId: id,
                      isLiveMatch: isLive,
                      openLiveTab: isLive,
                    ),
                  ),
                );
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.key,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.cardTitle,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          [
                            if (seriesType.isNotEmpty) seriesType,
                            '$count ${count == 1 ? 'Match' : 'Matches'}',
                          ].join(' • '),
                          style: AppTypography.secondary,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.secondary,
                    size: AppSpacing.iconMD,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
