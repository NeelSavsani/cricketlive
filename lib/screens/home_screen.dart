import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/news_model.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/bottom_menu.dart';
import '../widgets/exit_confirmation_dialog.dart';
import '../widgets/news_card.dart';
import 'match_info_screen.dart';
import 'view_all_updates_screen.dart';

const double _carouselPageInset = 10;
const double _matchListTopPadding = 18;
const double _matchListBottomPadding = 20;
const double _matchCarouselHeight = 205;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedDestination = 0;
  Map<String, dynamic>? _matchesData;
  bool _matchesError = false;
  bool _initialLoading = true;
  Future<Map<String, dynamic>>? _fetchInFlight;
  Timer? _refreshTimer;
  Timer? _newsTimer;
  List<NewsModel> _news = const [];
  bool _newsError = false;
  bool _newsRefreshing = false;
  bool _refreshing = false;
  bool _showingExitDialog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInitialData();
    _newsTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => refreshNews(),
    );
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => refreshMatches(),
    );
  }

  Future<void> _loadInitialData() async {
    await Future.wait([refreshMatches(), refreshNews()]);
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

  Future<void> refreshMatches() async {
    if (_refreshing || !mounted) return;
    _refreshing = true;
    try {
      final data = await _fetchMatches();
      if (!mounted) return;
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
      setState(() {
        _news = news;
        _newsError = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _newsError = true;
      });
      debugPrint('Unable to refresh news: $error');
    } finally {
      _newsRefreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshMatches();
      refreshNews();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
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
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            elevation: 0,
            toolbarHeight: 40,
            titleSpacing: 20,
            title: Text(
              _selectedDestination == 0
                  ? 'CRICKET LIVE'
                  : BottomMenu.labels[_selectedDestination],
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
                letterSpacing: 0.3,
              ),
            ),
          ),
          bottomNavigationBar: BottomMenu(
            currentIndex: _selectedDestination,
            onTap: (index) => setState(() => _selectedDestination = index),
          ),
          body: _selectedDestination != 0
              ? Center(child: Text(BottomMenu.labels[_selectedDestination]))
              : _initialLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Container(
                      color: Colors.white,
                      height: 40,
                      alignment: Alignment.centerLeft,
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        labelColor: AppColors.appPrimary,
                        unselectedLabelColor: AppColors.secondary,
                        labelStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                        indicatorColor: AppColors.appPrimary,
                        indicatorWeight: 4,
                        indicatorSize: TabBarIndicatorSize.label,
                        dividerColor: Colors.transparent,
                        tabs: const [
                          Tab(text: 'FEATURED'),
                          Tab(text: 'LIVE'),
                        ],
                      ),
                    ),
                    Expanded(child: _buildMatchTabs()),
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
    return TabBarView(
      children: [
        _buildMatchList(matches, showNews: true, status: status),
        _buildMatchList(
          matches.where((match) {
            final matchStatus =
                match['match_status']?.toString().toLowerCase() ?? '';
            return matchStatus.contains('live');
          }).toList(),
          status: status,
        ),
      ],
    );
  }

  Widget _buildMatchList(
    List matches, {
    bool showNews = false,
    Widget? status,
  }) {
    return RefreshIndicator(
      onRefresh: () async {
        await refreshMatches();
        if (showNews) await refreshNews();
      },
      child: LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal - _carouselPageInset,
            _matchListTopPadding,
            AppSpacing.screenHorizontal - _carouselPageInset,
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
            else
              MatchCarousel(key: ValueKey(matches.length), matches: matches),
            if (showNews) ...[
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _carouselPageInset,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'LATEST UPDATES',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('VIEW ALL', style: TextStyle(fontSize: 12)),
                              Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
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

  const MatchCarousel({super.key, required this.matches});

  @override
  State<MatchCarousel> createState() => _MatchCarouselState();
}

class _MatchCarouselState extends State<MatchCarousel> {
  late PageController _pageController;
  int currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: widget.matches.length > 1 ? widget.matches.length * 1000 : 0,
      viewportFraction: 1.0,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 205,
          child: PageView.builder(
            controller: _pageController,
            itemCount: widget.matches.length == 1 ? 1 : null,
            clipBehavior: Clip.hardEdge,
            physics: widget.matches.length == 1
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            pageSnapping: true,
            onPageChanged: (index) {
              setState(() {
                currentIndex = index % widget.matches.length;
              });
            },
            itemBuilder: (context, index) {
              final match = Map<String, dynamic>.from(
                widget.matches[index % widget.matches.length],
              );

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _carouselPageInset,
                ),
                child: MatchCard(match: match),
              );
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.matches.length, (index) {
              final isSelected = currentIndex == index;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                height: 5,
                width: isSelected ? 18 : 12,
                decoration: BoxDecoration(
                  color: isSelected ? Colors.black : const Color(0xFFD6D6D6),
                  borderRadius: BorderRadius.circular(10),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class MatchCard extends StatelessWidget {
  final Map<String, dynamic> match;

  const MatchCard({super.key, required this.match});

  void _openMatch(BuildContext context, {int initialTab = 0}) {
    final id = match['match_id']?.toString() ?? '';
    if (id.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Match ID is unavailable.')));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            MatchInfoScreen(matchId: id, initialTab: initialTab),
      ),
    );
  }

  String _text(dynamic value, [String fallback = '']) {
    return value?.toString() ?? fallback;
  }

  bool get isLive {
    final status = _text(match['match_status']).toLowerCase();
    return status == 'live' || status.contains('live');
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
    final toss = _text(match['toss']);

    if (toss.isEmpty) return '';

    final lowerToss = toss.toLowerCase();

    if (lowerToss.contains('opted to bowl')) {
      final teamA = _text(match['team_a']).toLowerCase();
      final teamB = _text(match['team_b']).toLowerCase();

      if (teamA.isNotEmpty && lowerToss.contains(teamA)) {
        return '${_text(match['team_a_short'])} opted to bowl';
      }

      if (teamB.isNotEmpty && lowerToss.contains(teamB)) {
        return '${_text(match['team_b_short'])} opted to bowl';
      }
    }

    return '';
  }

  String _score(dynamic value, String teamName) {
    final innings = _getInnings(value);

    if (innings == null) {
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

    if (dateTime.isEmpty) return null;

    return DateTime.tryParse(dateTime);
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
        : _score(match['team_a_score'], _text(match['team_a']));

    final teamBScore = hideScores
        ? ''
        : _score(match['team_b_score'], _text(match['team_b']));

    final battingTeam = _battingTeam();

    final showCountdown =
        difference != null &&
        difference.inSeconds > 0 &&
        difference <= const Duration(hours: 24);

    final showDaysSchedule =
        difference != null && difference > const Duration(hours: 24);

    final tossDecision = _tossDecision();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openMatch(context),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border, width: 1),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          series,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$matchNumber - $matchDate - $matchTime',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 27,
                    color: Colors.black,
                  ),
                ],
              ),
            ),

            // Team A
            _buildTeamRow(
              teamName: teamA,
              score: teamAScore,
              imageUrl: _text(match['team_a_img']),
              isBatting: !hideScores && battingTeam == 'A',
            ),

            const SizedBox(height: 9),

            // Team B
            _buildTeamRow(
              teamName: teamB,
              score: teamBScore,
              imageUrl: _text(match['team_b_img']),
              isBatting: !hideScores && battingTeam == 'B',
            ),

            const SizedBox(height: 12),

            // Match schedule, countdown, toss or result
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: showCountdown && tossDecision.isNotEmpty
                  ? Text(
                      tossDecision,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.result,
                      ),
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
                      isLive ? 'Match in progress' : result,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.result,
                      ),
                    ),
            ),

            const SizedBox(height: 7),

            const Divider(height: 1, thickness: 0.8, color: AppColors.border),

            SizedBox(
              height: 34,
              child: Row(
                children: [
                  if (isLive)
                    Container(
                      margin: const EdgeInsets.only(left: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.appPrimary.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, color: Colors.white, size: 7),
                          SizedBox(width: 5),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              color: AppColors.appPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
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
                      style: TextStyle(fontSize: 10),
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
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: imageUrl.isNotEmpty
                ? Image.network(
                    imageUrl,
                    height: 22,
                    width: 22,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                        height: 22,
                        width: 22,
                        child: Icon(
                          Icons.sports_cricket,
                          size: 19,
                          color: Colors.grey,
                        ),
                      );
                    },
                  )
                : const SizedBox(
                    height: 22,
                    width: 22,
                    child: Icon(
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
                fontSize: 14,
                fontWeight: isBatting ? FontWeight.w800 : FontWeight.w500,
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
                fontWeight: isBatting ? FontWeight.w800 : FontWeight.w400,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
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
        style: TextStyle(fontSize: 12, color: AppColors.appPrimary),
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
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
