
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'services/api_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class AppColors {
  static const background = Color(0xFFF5F5F5);
  static const primary = Color(0xFF171717);
  static const secondary = Color(0xFF777777);
  static const border = Color(0xFFD0D0D0);
  static const result = Color(0xFFD9535B);
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Cricket Live',
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  static const _navigationLabels = ['Home', 'Matches', 'Contest', 'Updates', 'More'];
  static const _navigationIcons = [
    'assets/icons/home_outline.svg',
    'assets/icons/matches_outline.svg',
    'assets/icons/contest_outline.svg',
    'assets/icons/updates_outline.svg',
    'assets/icons/more_outline.svg',
  ];
  int _selectedDestination = 0;
  late Future<Map<String, dynamic>> matchesFuture;
  Future<Map<String, dynamic>>? _fetchInFlight;
  Timer? _refreshTimer;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    matchesFuture = _fetchMatches();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => refreshMatches(),
    );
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
        matchesFuture = Future.value(data);
      });
    } catch (error) {
      // Keep the last successful scores visible and retry on the next tick.
      debugPrint('Unable to refresh matches: $error');
    } finally {
      _refreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshMatches();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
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
                : _navigationLabels[_selectedDestination],
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: 0.3,
            ),
          ),
        ),
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.secondary,
          unselectedItemColor: AppColors.secondary,
          currentIndex: _selectedDestination,
          onTap: (index) => setState(() => _selectedDestination = index),
          items: List.generate(_navigationLabels.length, (index) {
            return BottomNavigationBarItem(
              icon: SvgPicture.asset(
                _navigationIcons[index],
                width: 24,
                height: 24,
                colorFilter: const ColorFilter.mode(
                  AppColors.secondary,
                  BlendMode.srcIn,
                ),
              ),
              label: _navigationLabels[index],
            );
          }),
        ),
        body: _selectedDestination != 0
            ? Center(child: Text(_navigationLabels[_selectedDestination]))
            : Column(
          children: [
            Container(
              color: Colors.white,
              height: 40,
              alignment: Alignment.centerLeft,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: Colors.black,
                unselectedLabelColor: AppColors.secondary,
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                indicatorColor: Colors.black,
                indicatorWeight: 4,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'FEATURED'),
                  Tab(text: 'LIVE'),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: matchesFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Unable to load matches.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: Text('No data available'),
                    );
                  }

                  final data = snapshot.data!;
                  final List matches = data['data'] is List
                      ? data['data'] as List
                      : [];

                  return TabBarView(
                    children: [
                      _buildMatchList(matches),
                      _buildMatchList(
                        matches.where((match) {
                          final status = match['match_status']
                              ?.toString()
                              .toLowerCase() ??
                              '';
                          return status == 'live' ||
                              status.contains('live');
                        }).toList(),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchList(List matches) {
    if (matches.isEmpty) {
      return const Center(
        child: Text(
          'No matches available',
          style: TextStyle(color: AppColors.secondary),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: refreshMatches,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(9, 18, 9, 20),
        children: [
          MatchCarousel(key: ValueKey(matches.length), matches: matches),
        ],
      ),
    );
  }
}

class MatchCarousel extends StatefulWidget {
  final List matches;

  const MatchCarousel({
    super.key,
    required this.matches,
  });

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
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: MatchCard(match: match),
              );
            },
          ),
        ),
        const SizedBox(height: 2),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.matches.length,
                  (index) {
                final isSelected = currentIndex == index;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  height: 5,
                  width: isSelected ? 18 : 12,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.black
                        : const Color(0xFFD6D6D6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class MatchCard extends StatelessWidget {
  final Map<String, dynamic> match;

  const MatchCard({
    super.key,
    required this.match,
  });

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

      if (battingId.toLowerCase() ==
          _text(match['team_a']).toLowerCase()) {
        return 'A';
      }

      if (battingId.toLowerCase() ==
          _text(match['team_b']).toLowerCase()) {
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

      if (toss.contains(fullTeamName) &&
          toss.contains('opted to bowl')) {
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

  String _getScheduleText(
      DateTime matchDateTime,
      BuildContext context,
      ) {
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
    final hideScores = !isLive &&
        difference != null &&
        difference >= const Duration(hours: 1);

    final teamAScore = hideScores
        ? ''
        : _score(
      match['team_a_score'],
      _text(match['team_a']),
    );

    final teamBScore = hideScores
        ? ''
        : _score(
      match['team_b_score'],
      _text(match['team_b']),
    );

    final battingTeam = _battingTeam();

    final showCountdown = difference != null &&
        difference.inSeconds > 0 &&
        difference <= const Duration(hours: 24);

    final showDaysSchedule = difference != null &&
        difference > const Duration(hours: 24);

    final tossDecision = _tossDecision();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: AppColors.border,
          width: 1,
        ),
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

          const Divider(
            height: 1,
            thickness: 0.8,
            color: AppColors.border,
          ),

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
                      color: AppColors.result,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.circle,
                          color: Colors.white,
                          size: 7,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'LIVE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                const Spacer(),

                TextButton(
                  onPressed: () {},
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
                  onPressed: () {},
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.secondary,
                    padding: const EdgeInsets.only(
                      left: 5,
                      right: 12,
                    ),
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
                fontWeight:
                isBatting ? FontWeight.w800 : FontWeight.w500,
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
                fontWeight:
                isBatting ? FontWeight.w800 : FontWeight.w400,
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

  const CountdownText({
    super.key,
    required this.targetTime,
  });

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? timer;

  @override
  void initState() {
    super.initState();

    timer = Timer.periodic(
      const Duration(seconds: 1),
          (_) {
        if (mounted) {
          setState(() {});
        }
      },
    );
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
          color: AppColors.result,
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
        color: AppColors.primary,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
