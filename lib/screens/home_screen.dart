import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/news_model.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/app_header.dart';
import '../widgets/bottom_menu.dart';
import '../widgets/exit_confirmation_dialog.dart';
import '../widgets/news_card.dart';
import 'match_info_screen.dart';
import 'matches_screen.dart';
import 'view_all_updates_screen.dart';

const double _carouselPageGap = AppSpacing.cardGap;
const double _matchListTopPadding = AppSpacing.listTop;
// Last card already includes AppSpacing.cardGap (12px) bottom margin.
const double _matchListBottomPadding = 0;
const double _matchCarouselHeight = 209;

class HomeScreen extends StatefulWidget {
  final bool hasPreloadedData;
  final Map<String, dynamic>? initialMatchesData;
  final bool initialMatchesError;
  final Map<String, dynamic>? initialLiveMatchesData;
  final bool initialLiveMatchesError;
  final List<NewsModel>? initialNews;
  final bool initialNewsError;

  const HomeScreen({
    super.key,
    this.hasPreloadedData = false,
    this.initialMatchesData,
    this.initialMatchesError = false,
    this.initialLiveMatchesData,
    this.initialLiveMatchesError = false,
    this.initialNews,
    this.initialNewsError = false,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedDestination = 0;
  Map<String, dynamic>? _matchesData;
  bool _matchesError = false;
  Map<String, dynamic>? _liveMatchesData;
  bool _liveMatchesError = false;
  bool _liveMatchesRefreshing = false;
  bool _initialLoading = true;
  Future<Map<String, dynamic>>? _fetchInFlight;
  Timer? _refreshTimer;
  Timer? _liveMatchesTimer;
  Timer? _newsTimer;
  List<NewsModel> _news = const [];
  bool _newsError = false;
  bool _newsRefreshing = false;
  bool _refreshing = false;
  bool _showingExitDialog = false;
  bool _matchesTabMounted = false;
  String? _lastMatchesSignature;
  String? _lastLiveMatchesSignature;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.hasPreloadedData) {
      _matchesData = widget.initialMatchesData;
      _matchesError = widget.initialMatchesError;
      if (_matchesData != null) {
        _lastMatchesSignature = _matchListSignature(_matchesData!);
      }
      _liveMatchesData = widget.initialLiveMatchesData;
      _liveMatchesError = widget.initialLiveMatchesError;
      if (_liveMatchesData != null) {
        _lastLiveMatchesSignature = _matchListSignature(_liveMatchesData!);
      }
      _news = widget.initialNews ?? const [];
      _newsError = widget.initialNewsError;
      _initialLoading = false;
    } else {
      _loadInitialData();
    }
    // News changes infrequently; refresh every 30s to avoid blocking the UI thread.
    _newsTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_isRouteActive) refreshNews();
      },
    );
    _refreshTimer = Timer.periodic(
      ApiService.autoRefreshInterval,
      (_) {
        if (_isRouteActive) refreshMatches();
      },
    );
    _liveMatchesTimer = Timer.periodic(
      ApiService.autoRefreshInterval,
      (_) {
        if (_isRouteActive) refreshLiveMatches();
      },
    );
  }

  bool get _isRouteActive =>
      mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  Future<void> _loadInitialData() async {
    await Future.wait([refreshMatches(), refreshLiveMatches(), refreshNews()]);
    if (mounted) setState(() => _initialLoading = false);
  }

  Future<Map<String, dynamic>> _fetchMatches() {
    final existing = _fetchInFlight;
    if (existing != null) return existing;

    final request = ApiService().fetchMatches().whenComplete(() {
      _fetchInFlight = null;
    });
    _fetchInFlight = request;
    return request;
  }

  String _matchListSignature(Map<String, dynamic> payload) {
    final list = payload['data'];
    if (list is! List || list.isEmpty) return '0';
    final buf = StringBuffer('${list.length}');
    for (final item in list) {
      if (item is Map) {
        buf
          ..write('|')
          ..write(item['match_id'])
          ..write(':')
          ..write(item['match_status'])
          ..write(':')
          ..write(item['team_a_scores'])
          ..write(':')
          ..write(item['team_a_over'])
          ..write(':')
          ..write(item['team_b_scores'])
          ..write(':')
          ..write(item['team_b_over'])
          ..write(':')
          ..write(item['min_rate'])
          ..write(':')
          ..write(item['max_rate'])
          ..write(':')
          ..write(item['day_stumps'])
          ..write(':')
          ..write(item['need_run_ball'])
          ..write(':')
          ..write(item['trail_lead']);
      }
    }
    return buf.toString();
  }

  Future<void> refreshMatches() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final data = await _fetchMatches();
      if (!mounted) return;
      final sig = _matchListSignature(data);
      if (_matchesData != null && !_matchesError && sig == _lastMatchesSignature) {
        return;
      }
      _lastMatchesSignature = sig;
      setState(() {
        _matchesData = data;
        _matchesError = false;
      });
    } catch (error) {
      // Keep the last successful scores visible and retry on the next tick.
      if (mounted && _matchesData == null) {
        setState(() => _matchesError = true);
      }
      debugPrint('Unable to refresh matches: $error');
    } finally {
      _refreshing = false;
    }
  }

  Future<void> refreshNews() async {
    if (_newsRefreshing || !mounted) return;
    _newsRefreshing = true;
    try {
      final news = await ApiService().fetchNews();
      if (!mounted) return;
      final unchanged =
          !_newsError &&
          _news.length == news.length &&
          (_news.isEmpty ||
              (_news.first.title == news.first.title &&
                  _news.first.pubDate == news.first.pubDate &&
                  _news.last.title == news.last.title));
      if (unchanged) return;
      setState(() {
        _news = news;
        _newsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      if (_news.isEmpty && !_newsError) {
        setState(() {
          _newsError = true;
        });
      }
      debugPrint('Unable to refresh news: $error');
    } finally {
      _newsRefreshing = false;
    }
  }

  Future<void> refreshLiveMatches() async {
    if (_liveMatchesRefreshing || !mounted) return;
    _liveMatchesRefreshing = true;
    try {
      final data = await ApiService().fetchLiveMatches();
      if (!mounted) return;
      final sig = _matchListSignature(data);
      if (_liveMatchesData != null &&
          !_liveMatchesError &&
          sig == _lastLiveMatchesSignature) {
        return;
      }
      _lastLiveMatchesSignature = sig;
      setState(() {
        _liveMatchesData = data;
        _liveMatchesError = false;
      });
    } catch (error) {
      if (mounted && _liveMatchesData == null) {
        setState(() => _liveMatchesError = true);
      }
      debugPrint('Unable to refresh live matches: $error');
    } finally {
      _liveMatchesRefreshing = false;
    }
  }

  List get _allLiveMatchList {
    final liveList = _liveMatchesData?['data'];
    return liveList is List ? liveList : const [];
  }

  List get _liveMatches {
    return _allLiveMatchList.where((match) {
      final status = match is Map
          ? match['match_status']?.toString().toLowerCase() ?? ''
          : '';
      final dayStumps = match is Map
          ? match['day_stumps']?.toString().trim() ?? ''
          : '';
      final hasStumps =
          status.contains('stumps') ||
          (dayStumps.isNotEmpty &&
              !const {
                '0',
                'false',
                'null',
                'none',
              }.contains(dayStumps.toLowerCase()));
      return !hasStumps;
    }).toList();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshMatches();
      refreshLiveMatches();
      refreshNews();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _liveMatchesTimer?.cancel();
    _newsTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _confirmExit() async {
    if (_showingExitDialog) return;
    _showingExitDialog = true;
    try {
      final exit = await ExitConfirmationDialog.show(context);
      if (exit && mounted) await SystemNavigator.pop();
    } finally {
      _showingExitDialog = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _confirmExit();
        },
        child: Scaffold(
          appBar: AppHeader(
            title: _selectedDestination == 0 || _selectedDestination == 1
                ? 'CRICKET LIVE'
                : BottomMenu.labels[_selectedDestination],
          ),
          bottomNavigationBar: BottomMenu(
            currentIndex: _selectedDestination,
            onTap: (index) => setState(() {
              _selectedDestination = index;
              if (index == 1) _matchesTabMounted = true;
            }),
          ),
          body: IndexedStack(
            index: _selectedDestination == 0
                ? 0
                : _selectedDestination == 1
                ? 1
                : 2,
            children: [
              _initialLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.appPrimary,
                      ),
                    )
                  : Column(
                      children: [
                        AppTabHeader(
                          tabs: [
                            const Tab(text: 'FEATURED'),
                            Tab(text: 'LIVE(${_liveMatches.length})'),
                          ],
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.cardGap / 2,
                            ),
                            child: _buildMatchTabs(),
                          ),
                        ),
                      ],
                    ),
              _matchesTabMounted
                  ? MatchesTabView(
                      isActive: _selectedDestination == 1,
                      liveMatches: _allLiveMatchList,
                      allMatches: _matchesData?['data'] is List
                          ? _matchesData!['data'] as List
                          : const [],
                      isLoading: _initialLoading,
                      hasError: _liveMatchesError && _matchesError,
                      onRefresh: () async {
                        await Future.wait([
                          refreshLiveMatches(),
                          refreshMatches(),
                        ]);
                      },
                    )
                  : const SizedBox.shrink(),
              Padding(
                padding: AppSpacing.screenPadding,
                child: Center(
                  child: Text(BottomMenu.labels[_selectedDestination]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMatchTabs() {
    final data = _matchesData?['data'];
    final List matches = data is List ? data : [];
    final Widget? status = _matchesError && _matchesData == null
        ? const Text(
            'Unable to load matches.',
            style: TextStyle(color: AppColors.secondary),
          )
        : null;
    final Widget? liveStatus = _liveMatchesError && _liveMatchesData == null
        ? const Text(
            'Unable to load live matches.',
            style: TextStyle(color: AppColors.secondary),
          )
        : null;
    return TabBarView(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardGap / 2,
          ),
          child: _buildMatchList(matches, showNews: true, status: status),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardGap / 2,
          ),
          child: _buildMatchList(
            _liveMatches,
            useLiveCardLayout: true,
            status: liveStatus,
          ),
        ),
      ],
    );
  }

  Widget _buildMatchList(
    List matches, {
    bool showNews = false,
    bool useLiveCardLayout = false,
    Widget? status,
  }) {
    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: () async {
        await refreshMatches();
        if (showNews) await refreshNews();
      },
      child: LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            0,
            _matchListTopPadding,
            0,
            _matchListBottomPadding,
          ),
          children: [
            if (status != null)
              status
            else if (matches.isEmpty)
              SizedBox(
                height: showNews
                    ? _matchCarouselHeight
                    : (constraints.maxHeight -
                              _matchListTopPadding -
                              _matchListBottomPadding)
                          .clamp(0.0, double.infinity),
                child: const Center(
                  child: Text(
                    'No matches available',
                    style: TextStyle(color: AppColors.secondary),
                  ),
                ),
              )
            else if (useLiveCardLayout)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var index = 0; index < matches.length; index++)
                    MatchCard(
                      match: Map<String, dynamic>.from(matches[index]),
                      useLiveCardLayout: true,
                    ),
                ],
              )
            else
              MatchCarousel(
                key: ValueKey(matches.length),
                matches: matches,
                useLiveCardLayout: useLiveCardLayout,
              ),
            if (showNews) ...[
              const SizedBox(height: AppSpacing.sectionGap),
              Padding(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'LATEST UPDATES',
                          style: AppTypography.sectionHeading.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) =>
                                  const ViewAllUpdatesScreen(),
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.secondary,
                            minimumSize: Size.zero,
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('VIEW ALL', style: AppTypography.button),
                              Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10,),
                    ..._newsCards(_news.take(5)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _newsCards(Iterable<NewsModel> news) {
    if (news.isEmpty) {
      return [
        Text(
          _newsError
              ? 'Unable to load news. Pull to refresh.'
              : 'No news available',
          style: const TextStyle(color: AppColors.secondary),
        ),
      ];
    }
    return news
        .map((item) => NewsCard(news: item, showCategoryBadge: true))
        .toList();
  }
}

class MatchCarousel extends StatefulWidget {
  final List matches;
  final bool useLiveCardLayout;

  const MatchCarousel({
    super.key,
    required this.matches,
    this.useLiveCardLayout = false,
  });

  @override
  State<MatchCarousel> createState() => _MatchCarouselState();
}

class _MatchCarouselState extends State<MatchCarousel> {
  final ScrollController _scrollController = ScrollController();
  double _cardWidth = 0;
  int currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_syncIndicator);
  }

  void _syncIndicator() {
    if (!_scrollController.hasClients || _cardWidth <= 0) return;
    final total = widget.matches.length;
    if (total <= 1) return;
    final stride = _cardWidth + _carouselPageGap;
    final nextIndex = (_scrollController.offset / stride).round().clamp(
      0,
      total - 1,
    );
    if (nextIndex != currentIndex && mounted) {
      setState(() => currentIndex = nextIndex);
    }
  }

  @override
  void didUpdateWidget(covariant MatchCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.matches.isEmpty) {
      currentIndex = 0;
    } else if (currentIndex >= widget.matches.length) {
      currentIndex = widget.matches.length - 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients && _cardWidth > 0) {
          final targetOffset = currentIndex * (_cardWidth + _carouselPageGap);
          _scrollController.jumpTo(
            targetOffset.clamp(
              0.0,
              _scrollController.position.maxScrollExtent,
            ),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_syncIndicator);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.matches.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: widget.useLiveCardLayout ? 180 : 209,
          child: LayoutBuilder(
            builder: (context, constraints) {
              _cardWidth = constraints.maxWidth;
              final stride = _cardWidth + _carouselPageGap;
              return ListView.separated(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                itemCount: total,
                clipBehavior: Clip.hardEdge,
                physics: total <= 1
                    ? const NeverScrollableScrollPhysics()
                    : _CardSnapScrollPhysics(itemExtent: stride),
                separatorBuilder: (context, index) =>
                    const SizedBox(width: _carouselPageGap),
                itemBuilder: (context, index) {
                  final match = Map<String, dynamic>.from(
                    widget.matches[index],
                  );
                  return SizedBox(
                    width: _cardWidth,
                    child: MatchCard(
                      match: match,
                      useLiveCardLayout: widget.useLiveCardLayout,
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (total > 0)
          _CarouselDotIndicator(
            itemCount: total,
            currentIndex: currentIndex,
          ),
      ],
    );
  }
}

class _CardSnapScrollPhysics extends ScrollPhysics {
  final double itemExtent;

  const _CardSnapScrollPhysics({required this.itemExtent, super.parent});

  @override
  _CardSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _CardSnapScrollPhysics(
      itemExtent: itemExtent,
      parent: buildParent(ancestor),
    );
  }

  double _getPage(ScrollMetrics position) => position.pixels / itemExtent;

  double _getPixels(double page) => page * itemExtent;

  double _getTargetPixels(
    ScrollMetrics position,
    Tolerance tolerance,
    double velocity,
  ) {
    var page = _getPage(position);
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    return _getPixels(
      page.roundToDouble(),
    ).clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = _getTargetPixels(position, tolerance, velocity);
    if (target != position.pixels) {
      return ScrollSpringSimulation(
        spring,
        position.pixels,
        target,
        velocity,
        tolerance: tolerance,
      );
    }
    return null;
  }

  @override
  bool get allowImplicitScrolling => false;
}

class _CarouselDotIndicator extends StatelessWidget {
  final int itemCount;
  final int currentIndex;

  const _CarouselDotIndicator({
    required this.itemCount,
    required this.currentIndex,
  });

  static const int _maxVisibleDots = 5;
  static const double _activeSize = 12;
  static const double _adjacentSize = 9;
  static const double _outerSize = 5;

  @override
  Widget build(BuildContext context) {
    final visibleCount = itemCount < _maxVisibleDots
        ? itemCount
        : _maxVisibleDots;
    final clampedIndex = currentIndex.clamp(0, itemCount - 1);
    final windowStart = itemCount <= _maxVisibleDots
        ? 0
        : (clampedIndex - 2).clamp(0, itemCount - _maxVisibleDots);
    final activeDotIndex = clampedIndex - windowStart;

    return SizedBox(
      height: _activeSize,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(visibleCount, (dotIndex) {
            final distance = (dotIndex - activeDotIndex).abs();
            final size = distance == 0
                ? _activeSize
                : distance == 1
                ? _adjacentSize
                : _outerSize;
            final isActive = distance == 0;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: isActive ? AppColors.appPrimary : AppColors.border,
                shape: BoxShape.circle,
              ),
            );
          }),
        ),
      ),
    );
  }
}

class MatchCard extends StatelessWidget {
  final Map<String, dynamic> match;
  final bool useLiveCardLayout;

  const MatchCard({
    super.key,
    required this.match,
    this.useLiveCardLayout = false,
  });

  void _openMatch(
    BuildContext context, {
    int initialTab = 0,
    bool openLiveTab = false,
  }) {
    final id = match['match_id']?.toString() ?? '';
    if (id.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Match ID is unavailable.')));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => MatchInfoScreen(
          matchId: id,
          initialTab: initialTab,
          isLiveMatch: isLive,
          openLiveTab: openLiveTab,
        ),
      ),
    );
  }

  String _text(dynamic value, [String fallback = '']) {
    return value?.toString() ?? fallback;
  }

  bool get isLive {
    final status = _text(match['match_status']).toLowerCase();
    return status.contains('live') ||
        status.contains('stumps') ||
        _dayStumpsText.isNotEmpty;
  }

  bool get _isActivelyLive {
    final status = _text(match['match_status']).toLowerCase();
    return isLive && !status.contains('stumps') && _dayStumpsText.isEmpty;
  }

  bool get _isTestMatch =>
      _text(match['match_type']).toLowerCase().contains('test') ||
      _text(match['matchs']).toLowerCase().contains('test');

  String get _dayStumpsText {
    if (!_isTestMatch) return '';
    final raw = _text(match['day_stumps']).trim();
    final hasStumpsStatus = _text(match['match_status'])
        .toLowerCase()
        .contains('stumps');
    if (raw.isNotEmpty &&
        !const {'0', 'false', 'null', 'none'}.contains(raw.toLowerCase())) {
      if (raw.toLowerCase().contains('stump')) return raw;
      final day = int.tryParse(raw);
      if (day != null && day > 0) return 'Day $day Stumps';
      return hasStumpsStatus ? '$raw Stumps' : raw;
    }
    if (!hasStumpsStatus) return '';
    final day = int.tryParse(_text(match['test_stumps']));
    return day != null && day > 0 ? 'Day $day Stumps' : 'Stumps';
  }

  bool get hasStarted {
    final explicitStart =
        [
          match['is_started'],
          match['isStarted'],
          match['match_started'],
          match['matchStarted'],
          match['started'],
        ].any((value) {
          final text = _text(value).toLowerCase();
          return value == true ||
              text == '1' ||
              text == 'true' ||
              text == 'yes';
        });
    if (explicitStart) return true;

    final inning = _currentInning();
    if (inning != null && inning > 0) return true;

    final status = _text(match['match_status']).toLowerCase();
    if (status.contains('in progress') ||
        status.contains('innings') ||
        status.contains('stumps')) {
      return true;
    }

    for (final rawScore in [match['team_a_score'], match['team_b_score']]) {
      final innings = _getInnings(rawScore);
      if (innings == null) continue;
      final runs = num.tryParse(innings['score']?.toString() ?? '') ?? 0;
      final wickets = num.tryParse(innings['wicket']?.toString() ?? '') ?? 0;
      final overs = num.tryParse(innings['over']?.toString() ?? '') ?? 0;
      if (runs > 0 || wickets > 0 || overs > 0) return true;
    }
    return false;
  }

  Map<String, dynamic>? _getInnings(dynamic value) {
    if (value is! Map) return null;

    for (final entry in value.entries) {
      if (entry.key.toString() == 'team_id') continue;

      if (entry.value is Map) {
        return Map<String, dynamic>.from(entry.value);
      }
    }

    return null;
  }

  String _battingTeam() {
    final teamAId = _text(match['team_a_id']);
    final teamBId = _text(match['team_b_id']);

    final battingId = _text(
      match['batting_team_id'] ??
          match['current_batting_team_id'] ??
          match['batting_team'],
    );

    if (battingId.isNotEmpty) {
      if (battingId == teamAId) return 'A';
      if (battingId == teamBId) return 'B';

      if (battingId.toLowerCase() == _text(match['team_a']).toLowerCase()) {
        return 'A';
      }

      if (battingId.toLowerCase() == _text(match['team_b']).toLowerCase()) {
        return 'B';
      }

      if (battingId.toLowerCase() ==
          _text(match['team_a_short']).toLowerCase()) {
        return 'A';
      }

      if (battingId.toLowerCase() ==
          _text(match['team_b_short']).toLowerCase()) {
        return 'B';
      }
    }

    final teamAInnings = _getInnings(match['team_a_score']);
    final teamBInnings = _getInnings(match['team_b_score']);

    if (teamAInnings != null && teamBInnings == null) {
      return 'A';
    }

    if (teamBInnings != null && teamAInnings == null) {
      return 'B';
    }

    return '';
  }

  String _tossDecision() {
    final rawToss = _text(match['toss']).trim();
    final lowerToss = rawToss.toLowerCase();
    var winner = _firstTossValue([
      match['toss_winning_team'],
      match['toss_winner'],
      match['toss_won_by'],
      match['toss_winner_team'],
    ]);
    var decision = _firstTossValue([
      match['toss_result'],
      match['toss_decision'],
      match['toss_choice'],
    ]);

    final tossChoice = RegExp(
      r'(?:opted|elected)\s+to\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(rawToss);
    if (decision.isEmpty && tossChoice != null) {
      decision = tossChoice.group(1)!.trim();
    }
    if (decision.isEmpty &&
        const {
          'bat',
          'bowl',
          'field',
          'batting',
          'bowling',
        }.contains(lowerToss)) {
      decision = rawToss;
    }
    if (winner.isEmpty && rawToss.isNotEmpty) {
      final teamA = _text(match['team_a']).toLowerCase();
      final teamAShort = _text(match['team_a_short']).toLowerCase();
      final teamB = _text(match['team_b']).toLowerCase();
      final teamBShort = _text(match['team_b_short']).toLowerCase();
      if ((teamA.isNotEmpty && lowerToss.contains(teamA)) ||
          (teamAShort.isNotEmpty && lowerToss.contains(teamAShort))) {
        winner = _text(match['team_a']);
      } else if ((teamB.isNotEmpty && lowerToss.contains(teamB)) ||
          (teamBShort.isNotEmpty && lowerToss.contains(teamBShort))) {
        winner = _text(match['team_b']);
      }
    }
    if (winner.isEmpty || decision.isEmpty) return '';

    final side = _teamSide(winner);
    final teamName = side == 'A'
        ? _text(match['team_a_short'], _text(match['team_a']))
        : side == 'B'
        ? _text(match['team_b_short'], _text(match['team_b']))
        : winner;
    final choice = decision
        .replaceFirst(
          RegExp(r'^(have\s+)?opted\s+to\s+', caseSensitive: false),
          '',
        )
        .replaceFirst(RegExp(r'^elected\s+to\s+', caseSensitive: false), '')
        .trim();
    return '$teamName opted to $choice';
  }

  String get _tossIconAsset {
    final choice = [
      match['toss_result'],
      match['toss_decision'],
      match['toss_choice'],
      match['toss'],
    ].map((value) => _text(value).toLowerCase()).join(' ');
    if (choice.contains('bowl') || choice.contains('field')) {
      return 'assets/icons/ball.svg';
    }
    if (choice.contains('bat')) return 'assets/icons/bat.svg';
    return '';
  }

  String _firstTossValue(Iterable<dynamic> values) {
    for (final value in values) {
      final text = _text(value).trim();
      final lower = text.toLowerCase();
      if (text.isNotEmpty &&
          !const {
            '0',
            'null',
            'none',
            'pending',
            'not decided',
            'undecided',
          }.contains(lower)) {
        return text;
      }
    }
    return '';
  }

  String _teamSide(dynamic value) {
    final team = _text(value).toLowerCase();
    if (team.isEmpty) return '';
    if (team == _text(match['team_a_id']).toLowerCase() ||
        team == _text(match['team_a']).toLowerCase() ||
        team == _text(match['team_a_short']).toLowerCase()) {
      return 'A';
    }
    if (team == _text(match['team_b_id']).toLowerCase() ||
        team == _text(match['team_b']).toLowerCase() ||
        team == _text(match['team_b_short']).toLowerCase()) {
      return 'B';
    }
    return '';
  }

  int? _currentInning() {
    final value = match['current_inning'];
    if (value is num) return value.toInt();
    final text = _text(value);
    final numeric = int.tryParse(text);
    if (numeric != null) return numeric;
    final found = RegExp(r'\d+').firstMatch(text);
    return found == null ? null : int.tryParse(found.group(0)!);
  }

  String _liveSummary() {
    if (!isLive) return '';
    final inning = _currentInning();
    final teamAInnings = _getInnings(match['team_a_score']);
    final teamBInnings = _getInnings(match['team_b_score']);
    final firstInnings =
        inning == 1 ||
        (inning == null && (teamAInnings == null || teamBInnings == null));

    if (firstInnings) {
      return _tossDecision();
    }

    final battingSide = _teamSide(
      match['batting_team_id'] ??
          match['current_batting_team_id'] ??
          match['batting_team'],
    );
    final battingName = battingSide == 'A'
        ? _text(match['team_a_short'], _text(match['team_a']))
        : battingSide == 'B'
        ? _text(match['team_b_short'], _text(match['team_b']))
        : _text(match['batting_team']);
    if (battingName.isEmpty) return '';

    final requirement = _text(match['need_run_ball']);
    final numbers = RegExp(r'\d+')
        .allMatches(requirement)
        .map((match) => match.group(0)!)
        .toList();
    final runs = numbers.isNotEmpty
        ? numbers[0]
        : _text(
            match['need_run'] ?? match['need_runs'] ?? match['runs_needed'],
          );
    final balls = numbers.length > 1
        ? numbers[1]
        : _text(
            match['need_ball'] ??
                match['need_balls'] ??
                match['balls_remaining'],
          );
    if (runs.isEmpty || balls.isEmpty) return '';
    return '$battingName needs $runs runs in $balls balls';
  }

  String _score(
    dynamic value,
    String teamName, {
    String fallbackScore = '',
    String fallbackOver = '',
  }) {
    final innings = _getInnings(value);

    if (innings == null) {
      if (fallbackScore.isNotEmpty) {
        return fallbackOver.isEmpty
            ? fallbackScore
            : '$fallbackScore ($fallbackOver)';
      }
      if (isLive && !hasStarted) return '';
      if (isLive && hasStarted) return '0-0 (0)';

      final toss = _text(match['toss']).toLowerCase();
      final fullTeamName = _text(teamName).toLowerCase();

      if (toss.contains(fullTeamName) && toss.contains('opted to bowl')) {
        return 'BALL';
      }

      return '0-0 (0)';
    }

    final runs = innings['score'] ?? 0;
    final wickets = innings['wicket'] ?? 0;
    final overs = innings['over'] ?? '0';

    return '$runs-$wickets ($overs)';
  }

  DateTime? _getMatchDateTime() {
    final dateTime = _text(match['date_time']);
    if (dateTime.isNotEmpty) {
      final parsed = DateTime.tryParse(dateTime);
      if (parsed != null) return parsed;
    }

    const months = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };

    int? day;
    int? month;
    int? year;

    // Parse upcomingMatches `date_wise`, e.g. "29 Dec 2026, Tuesday".
    final dateWise = _text(match['date_wise']);
    final wiseMatch = RegExp(
      r'(\d{1,2})\s+([A-Za-z]{3})\w*\s+(\d{4})',
    ).firstMatch(dateWise);
    if (wiseMatch != null) {
      day = int.tryParse(wiseMatch.group(1)!);
      month = months[wiseMatch.group(2)!.toLowerCase()];
      year = int.tryParse(wiseMatch.group(3)!);
    }

    // Fallback to `match_date`, e.g. "29-Dec".
    if (day == null || month == null || year == null) {
      final matchDate = _text(match['match_date']);
      final shortMatch = RegExp(
        r'(\d{1,2})[\s\-]+([A-Za-z]{3})',
      ).firstMatch(matchDate);
      if (shortMatch != null) {
        day = int.tryParse(shortMatch.group(1)!);
        month = months[shortMatch.group(2)!.toLowerCase()];
        final now = DateTime.now();
        year = now.year;
        if (day != null && month != null) {
          final candidate = DateTime(year, month, day);
          if (candidate.isBefore(DateTime(now.year, now.month, now.day))) {
            year += 1;
          }
        }
      }
    }

    if (day == null || month == null || year == null) return null;

    var hour = 0;
    var minute = 0;
    final matchTime = _text(match['match_time']);
    final timeMatch = RegExp(
      r'(\d{1,2}):(\d{2})(?:\s*(AM|PM))?',
      caseSensitive: false,
    ).firstMatch(matchTime);
    if (timeMatch != null) {
      hour = int.tryParse(timeMatch.group(1)!) ?? 0;
      minute = int.tryParse(timeMatch.group(2)!) ?? 0;
      final period = timeMatch.group(3)?.toUpperCase();
      if (period == 'PM' && hour < 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;
    }

    return DateTime(year, month, day, hour, minute);
  }

  String _getScheduleText(DateTime matchDateTime, BuildContext context) {
    final difference = matchDateTime.difference(DateTime.now());
    final days = difference.inDays;

    final time = TimeOfDay.fromDateTime(matchDateTime);
    final formattedTime = time.format(context);

    final dayText = days == 1 ? '1 day' : '$days days';

    return '$dayText - $formattedTime';
  }

  @override
  Widget build(BuildContext context) {
    final series = _text(match['series'], 'Cricket Match');
    final matchNumber = _text(match['matchs']);
    final matchDate = _text(match['match_date']);
    final matchTime = _text(match['match_time']);

    final teamA = _text(match['team_a'], 'TEAM A');
    final teamB = _text(match['team_b'], 'TEAM B');

    final result = _text(match['result']);
    final matchDateTime = _getMatchDateTime();

    final difference = matchDateTime?.difference(DateTime.now());

    // Hide scores when the match is at least one hour away.
    // Live matches continue to show their scores.
    final hideScores =
        !isLive && difference != null && difference >= const Duration(hours: 1);

    final teamAScore = hideScores
        ? ''
        : _score(
            match['team_a_score'],
            _text(match['team_a']),
            fallbackScore: _text(match['team_a_scores']),
            fallbackOver: _text(match['team_a_over']),
          );

    final teamBScore = hideScores
        ? ''
        : _score(
            match['team_b_score'],
            _text(match['team_b']),
            fallbackScore: _text(match['team_b_scores']),
            fallbackOver: _text(match['team_b_over']),
          );

    final battingTeam = _battingTeam();

    final showCountdown =
        difference != null &&
        difference.inSeconds > 0 &&
        difference <= const Duration(hours: 24);

    final showDaysSchedule =
        difference != null && difference > const Duration(hours: 24);

    final tossDecision = _tossDecision();
    final liveSummary = _liveSummary();
    final dayStumps = _dayStumpsText;
    final isStumps = dayStumps.isNotEmpty;
    final liveCardStatus = dayStumps.isNotEmpty ? dayStumps : liveSummary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openMatch(context, openLiveTab: _isActivelyLive),
      child: Container(
        margin: EdgeInsets.only(
          bottom: useLiveCardLayout ? AppSpacing.cardGap : AppSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border, width: 1),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          series,
                          style: AppTypography.cardTitle.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (!useLiveCardLayout) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '$matchNumber • $matchDate • $matchTime',
                            style: AppTypography.secondary.copyWith(
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: AppSpacing.iconLG,
                    color: Colors.black,
                  ),
                ],
              ),
            ),

            if (useLiveCardLayout && isLive) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _liveTeam(
                        battingTeam == 'B' ? 'B' : 'A',
                        alignRight: false,
                      ),
                    ),
                    LiveStatusBadge(
                      isStumps: isStumps,
                      fontSize: 14,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                    ),
                    Expanded(
                      child: _liveTeam(
                        battingTeam == 'B' ? 'A' : 'B',
                        alignRight: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (liveCardStatus.isNotEmpty) ...[
                const Divider(
                  height: 1,
                  thickness: 0.8,
                  color: AppColors.border,
                ),
                SizedBox(
                  height: 33,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        if (liveCardStatus == tossDecision &&
                            _tossIconAsset.isNotEmpty) ...[
                          SvgPicture.asset(
                            _tossIconAsset,
                            width: 14,
                            height: 14,
                          ),
                          const SizedBox(width: 6),
                        ] else if (!isStumps) ...[
                          const Icon(
                            Icons.circle,
                            color: AppColors.appPrimary,
                            size: 7,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            liveCardStatus,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: isStumps
                                  ? AppColors.stumps
                                  : AppColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ] else ...[
              _buildTeamRow(
                teamName: battingTeam == 'B' ? teamB : teamA,
                score: battingTeam == 'B' ? teamBScore : teamAScore,
                imageUrl: _text(
                  match[battingTeam == 'B' ? 'team_b_img' : 'team_a_img'],
                ),
                isBatting: !hideScores && battingTeam.isNotEmpty,
              ),
              const SizedBox(height: 9),
              _buildTeamRow(
                teamName: battingTeam == 'B' ? teamA : teamB,
                score: battingTeam == 'B' ? teamAScore : teamBScore,
                imageUrl: _text(
                  match[battingTeam == 'B' ? 'team_a_img' : 'team_b_img'],
                ),
                isBatting: false,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: dayStumps.isNotEmpty
                    ? Text(
                        dayStumps,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.stumps,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : isLive && liveSummary.isNotEmpty
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (liveSummary == tossDecision &&
                              _tossIconAsset.isNotEmpty) ...[
                            SvgPicture.asset(
                              _tossIconAsset,
                              width: 14,
                              height: 14,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              liveSummary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.result,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      )
                    : tossDecision.isNotEmpty
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_tossIconAsset.isNotEmpty) ...[
                            SvgPicture.asset(
                              _tossIconAsset,
                              width: 14,
                              height: 14,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              tossDecision,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.result,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      )
                    : showCountdown
                    ? CountdownText(targetTime: matchDateTime!)
                    : showDaysSchedule
                    ? Text(
                        _getScheduleText(matchDateTime!, context),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : Text(
                        isLive && liveSummary.isNotEmpty ? liveSummary : result,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.result,
                        ),
                      ),
              ),
              const SizedBox(height: 7),
              const Divider(height: 1, thickness: 0.8, color: AppColors.border),
              SizedBox(
                height: 38,
                child: Row(
                  children: [
                    if (isLive)
                      isStumps
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: LiveStatusBadge(
                                isStumps: true,
                                fontSize: 12,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                margin: const EdgeInsets.only(
                                  left: AppSpacing.sm,
                                ),
                              ),
                            )
                          : LiveStatusBadge(
                              isStumps: false,
                              fontSize: 12,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              margin: const EdgeInsets.only(left: 4),
                            ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => _openMatch(context, initialTab: 4),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text(
                        'POINTS TABLE',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openMatch(context, initialTab: 3),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                        padding: const EdgeInsets.only(left: 5, right: 12),
                      ),
                      child: const Text(
                        'SCORE CARD',
                        style: TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getAllInnings(dynamic value) {
    if (value is! Map) return const [];
    final entries = <MapEntry<int, Map<String, dynamic>>>[];
    for (final entry in value.entries) {
      if (entry.key.toString() == 'team_id') continue;
      if (entry.value is Map) {
        final inningNum = int.tryParse(entry.key.toString()) ?? 0;
        entries.add(
          MapEntry(inningNum, Map<String, dynamic>.from(entry.value as Map)),
        );
      }
    }
    entries.sort((a, b) => a.key.compareTo(b.key));
    return entries.map((e) => e.value).toList();
  }

  Widget _liveTeam(String side, {required bool alignRight}) {
    final isTeamA = side == 'A';
    final fullName = _text(match[isTeamA ? 'team_a' : 'team_b']);
    final shortName = _text(
      match[isTeamA ? 'team_a_short' : 'team_b_short'],
      fullName,
    );
    final allInnings = _getAllInnings(
      match[isTeamA ? 'team_a_score' : 'team_b_score'],
    );
    final innings = allInnings.isNotEmpty ? allInnings.last : null;
    final previousInnings = allInnings.length > 1
        ? allInnings.sublist(0, allInnings.length - 1)
        : const <Map<String, dynamic>>[];
    final bowlingSide = _teamSide(
      match['balling_team'] ?? match['bowling_team'],
    );
    final score = !hasStarted
        ? ''
        : innings == null
        ? (bowlingSide == side ? '0-0' : '')
        : '${innings['score'] ?? 0}-${innings['wicket'] ?? 0}';
    final overs = !hasStarted
        ? ''
        : innings?['over']?.toString() ?? (bowlingSide == side ? '0' : '');
    final previousScoreText = previousInnings
        .map((inn) => '${inn['score'] ?? 0}-${inn['wicket'] ?? 0}')
        .join(' & ');
    final imageUrl = _text(match[isTeamA ? 'team_a_img' : 'team_b_img']);
    final avatar = Container(
      width: 44,
      height: 44,
      padding: const EdgeInsets.all(1),
      decoration: const BoxDecoration(
        color: AppColors.border,
        shape: BoxShape.circle,
      ),
      child: CircleAvatar(
        backgroundColor: Colors.white,
        backgroundImage: imageUrl.isEmpty
            ? null
            : ResizeImage(NetworkImage(imageUrl), width: 132, height: 132),
        child: imageUrl.isEmpty
            ? const Icon(Icons.sports_cricket, size: 18, color: Colors.grey)
            : null,
      ),
    );
    final details = Column(
      crossAxisAlignment: alignRight
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          shortName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
        if (previousInnings.isNotEmpty) ...[
          if (score.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignRight
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  text: score,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  children: [
                    if (overs.isNotEmpty)
                      TextSpan(
                        text: ' ($overs)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: AppColors.secondary,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
              ),
            ),
          if (previousScoreText.isNotEmpty)
            Text(
              '& $previousScoreText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppColors.secondary,
              ),
            ),
        ] else ...[
          if (score.isNotEmpty)
            Text(
              score,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          if (overs.isNotEmpty)
            Text(
              '$overs Overs',
              maxLines: 1,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.secondary,
              ),
            ),
        ],
      ],
    );
    return Row(
      mainAxisAlignment: alignRight
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: alignRight
          ? [Flexible(child: details), const SizedBox(width: 7), avatar]
          : [avatar, const SizedBox(width: 7), Flexible(child: details)],
    );
  }

  Widget _buildTeamRow({
    required String teamName,
    required String score,
    required String imageUrl,
    required bool isBatting,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            padding: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: imageUrl.isNotEmpty
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      cacheWidth: 96,
                      cacheHeight: 96,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.sports_cricket,
                        size: 19,
                        color: Colors.grey,
                      ),
                    )
                  : const Icon(
                      Icons.sports_cricket,
                      size: 19,
                      color: Colors.grey,
                    ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              teamName,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isBatting ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.primary,
              ),
            ),
          ),
          SizedBox(
            width: 145,
            child: Text(
              score,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isBatting ? FontWeight.w700 : FontWeight.w400,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LiveStatusBadge extends StatefulWidget {
  final bool isStumps;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  const LiveStatusBadge({
    super.key,
    required this.isStumps,
    required this.fontSize,
    required this.padding,
    required this.margin,
  });

  @override
  State<LiveStatusBadge> createState() => _LiveStatusBadgeState();
}

class _LiveStatusBadgeState extends State<LiveStatusBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);

  late final Animation<double> _fade = Tween<double>(
    begin: 0.35,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.isStumps
        ? Text(
            'STUMPS',
            style: TextStyle(
              color: AppColors.stumps,
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w600,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RepaintBoundary(
                child: FadeTransition(
                  opacity: _fade,
                  child: const Icon(
                    Icons.sensors,
                    color: AppColors.result,
                    size: 16,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Text(
                'Live',
                style: TextStyle(
                  color: AppColors.result,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );
    final badge = Container(
      margin: widget.margin,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: widget.isStumps
            ? AppColors.stumps.withValues(alpha: 0.18)
            : null,
        borderRadius: BorderRadius.circular(5),
      ),
      child: child,
    );
    return badge;
  }
}

class CountdownText extends StatefulWidget {
  final DateTime targetTime;

  const CountdownText({super.key, required this.targetTime});

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? timer;

  @override
  void initState() {
    super.initState();

    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.targetTime.difference(DateTime.now());

    if (remaining.inSeconds <= 0) {
      return const Text(
        'Match starting...',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.appPrimary,
        ),
      );
    }

    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);

    final countdown =
        '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';

    return Text(
      'Starting in: $countdown',
      style: const TextStyle(
        fontSize: 12,
        color: AppColors.appPrimary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
