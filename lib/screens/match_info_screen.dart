import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:share_plus/share_plus.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class MatchInfoScreen extends StatefulWidget {
  final String matchId;
  final int initialTab;
  final bool isLiveMatch;
  final bool openLiveTab;

  const MatchInfoScreen({
    super.key,
    required this.matchId,
    this.initialTab = 0,
    this.isLiveMatch = false,
    this.openLiveTab = false,
  });

  @override
  State<MatchInfoScreen> createState() => _MatchInfoScreenState();
}

class _MatchInfoScreenState extends State<MatchInfoScreen> {
  Map<String, dynamic>? _match;
  Map<String, dynamic>? _liveData;
  bool _liveLoading = false;
  bool _liveError = false;
  Timer? _liveRefreshTimer;
  String _venueImage = '';
  dynamic _squadData;
  dynamic _playingXiData;
  dynamic _benchPlayersData;
  dynamic _impactPlayersData;
  bool _usingFallbackSquad = false;
  bool _venueLoading = false;
  bool _squadLoading = false;
  bool _squadError = false;
  bool _squadRequested = false;
  Map<String, dynamic>? _commentaryData;
  bool _commentaryLoading = false;
  bool _commentaryError = false;
  bool _commentaryRequested = false;
  String? _selectedCommentaryInning;
  bool _loading = true;
  bool _fetching = false;
  bool _didNotBatExpanded = false;
  bool _inning1Expanded = true;
  bool _inning2Expanded = false;
  final PageStorageBucket _tabStorageBucket = PageStorageBucket();

  @override
  void initState() {
    super.initState();
    _fetch();
    if (widget.isLiveMatch) _startLiveRefresh();
  }

  void _startLiveRefresh() {
    if (_liveRefreshTimer != null) return;
    _loadLiveMatch();
    _liveRefreshTimer = Timer.periodic(
        const Duration(seconds: 2),
      (_) => _loadLiveMatch(),
    );
  }

  Future<void> _loadLiveMatch() async {
    if (_liveLoading || !mounted) return;
    setState(() {
      _liveLoading = true;
      _liveError = false;
    });
    try {
      final data = await ApiService().fetchLiveMatch(widget.matchId);
      if (!mounted) return;
      setState(() {
        _liveData = data;
        _liveLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _liveLoading = false;
        _liveError = true;
      });
      debugPrint('Unable to load live match: $error');
    }
  }

  Future<void> _fetch() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final match = await ApiService().fetchMatchInfo(widget.matchId);
      if (!mounted) return;
      setState(() {
        _match = match;
        _loading = false;
        _venueLoading = true;
      });
      if (_isLive) _startLiveRefresh();
      final venueId = match['venue_id']?.toString() ?? '';
      if (venueId.isNotEmpty) {
        try {
          final venue = await ApiService().fetchVenueDetail(venueId);
          const imageKeys = [
            'venue_img',
            'venue_image',
            'venue_photo',
            'image_url',
            'image',
            'photo',
            'img',
          ];
          final imageValue = imageKeys
              .map((key) => venue[key]?.toString().trim() ?? '')
              .firstWhere((value) => value.isNotEmpty, orElse: () => '');
          if (mounted) {
            setState(() {
              _venueImage = imageValue.startsWith('http')
                  ? imageValue
                  : imageValue.startsWith('/')
                  ? 'https://admin.latiyalinfotech.com$imageValue'
                  : imageValue.isNotEmpty
                  ? 'https://admin.latiyalinfotech.com/$imageValue'
                  : '';
              _venueLoading = false;
            });
          }
        } catch (error) {
          if (mounted) setState(() => _venueLoading = false);
          debugPrint('Unable to load venue image: $error');
        }
      } else if (mounted) {
        setState(() => _venueLoading = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      debugPrint('Unable to load match info: $error');
    } finally {
      _fetching = false;
    }
  }

  String _text(String key, [String fallback = '']) {
    final value = _match?[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  String _tossTableValue() {
    String firstValid(Iterable<String> values) {
      for (final value in values) {
        final text = value.trim();
        if (text.isNotEmpty &&
            !const {
              '0',
              'null',
              'none',
              'pending',
              'not decided',
              'undecided',
            }.contains(text.toLowerCase())) {
          return text;
        }
      }
      return '';
    }

    final winner = firstValid([
      _text('toss_winning_team'),
      _text('toss_winner'),
      _text('toss_won_by'),
      _text('toss_winner_team'),
    ]);
    final rawToss = _text('toss');
    final genericResult = _text('result');
    final validGenericResult = const {
      'bat',
      'bowl',
      'field',
      'batting',
      'bowling',
    }.contains(genericResult.toLowerCase());
    final decision = firstValid([
      _text('toss_result'),
      _text('toss_decision'),
      _text('toss_choice'),
      if (validGenericResult) genericResult,
    ]);
    if (winner.isNotEmpty && decision.isNotEmpty) {
      final winnerLower = winner.toLowerCase();
      final teamAId = _text('team_a_id').toLowerCase();
      final teamBId = _text('team_b_id').toLowerCase();
      final teamA = _text('team_a');
      final teamB = _text('team_b');
      final teamAShort = _text('team_a_short');
      final teamBShort = _text('team_b_short');
      final teamName =
          winnerLower == teamAId ||
              winnerLower == teamA.toLowerCase() ||
              winnerLower == teamAShort.toLowerCase()
          ? teamA
          : winnerLower == teamBId ||
                winnerLower == teamB.toLowerCase() ||
                winnerLower == teamBShort.toLowerCase()
          ? teamB
          : winner;
      final choice = decision
          .replaceFirst(
            RegExp(r'^(have\s+)?opted\s+to\s+', caseSensitive: false),
            '',
          )
          .replaceFirst(RegExp(r'^elected\s+to\s+', caseSensitive: false), '')
          .trim();
      return '$teamName have won the toss and have opted to $choice';
    }

    final lowerToss = rawToss.toLowerCase();
    if (firstValid([rawToss]).isNotEmpty &&
        (lowerToss.contains('opted to') || lowerToss.contains('elected to'))) {
      return rawToss;
    }
    return '';
  }

  String _liveText(String key, [String fallback = '']) {
    final value = _liveData?[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  Map<String, dynamic> _liveMap(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};

  Widget _livePanel(
    Widget child, {
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 11,
    ),
    double marginBottom = 8,
    double radius = 10,
  }) => Container(
    width: double.infinity,
    margin: EdgeInsets.only(bottom: marginBottom),
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFEBECEE), width: 1),
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  );

  int _ballsBowledInCurrentOver(String overText) {
    final parts = overText.split('.');
    if (parts.length < 2) return 0;
    return (int.tryParse(parts[1].trim()) ?? 0).clamp(0, 6);
  }

  bool _isLegalBall(String ball) {
    final token = ball.trim().toUpperCase();
    return token.isNotEmpty &&
        !token.contains('WD') &&
        !token.contains('NB') &&
        token != 'W.';
  }

  int _ballRuns(String ball) {
    final token = ball.trim().toUpperCase();
    final direct = int.tryParse(token);
    if (direct != null) return direct;
    final match = RegExp(r'\d+').firstMatch(token);
    final digits = match == null ? 0 : (int.tryParse(match.group(0)!) ?? 0);
    if (token.contains('WD') || token.contains('NB')) {
      return digits == 0 ? 1 : digits + 1;
    }
    return digits;
  }

  List<String> _extractBallsList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .split(RegExp(r'[\s,|]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  List<_OverSummary> _extractOverSummaries(
    Map<String, dynamic> data,
    String overText,
  ) {
    for (final key in const [
      'last4overs',
      'last_4_overs',
      'last_overs',
      'overs_history',
      'over_history',
    ]) {
      final raw = data[key];
      if (raw is List && raw.isNotEmpty) {
        final parsed = <_OverSummary>[];
        for (var i = 0; i < raw.length; i++) {
          final entry = raw[i];
          if (entry is! Map) continue;
          final balls = _extractBallsList(
            entry['balls'] ?? entry['ball'] ?? entry['over_balls'],
          );
          final overNum =
              int.tryParse(
                (entry['over'] ?? entry['over_no'] ?? '').toString().trim(),
              ) ??
              0;
          final legalCount = balls.where(_isLegalBall).length;
          final rawRuns = (entry['runs'] ?? entry['run'] ?? entry['total'] ?? '')
              .toString()
              .trim();
          final runs =
              int.tryParse(rawRuns) ??
              balls.fold<int>(0, (sum, b) => sum + _ballRuns(b));
          parsed.add(
            _OverSummary(
              overNumber: overNum,
              balls: balls,
              runs: runs,
              legalCount: legalCount,
              isCurrent: i == raw.length - 1,
            ),
          );
        }
        if (parsed.isNotEmpty) return parsed;
      }
    }

    final balls = _extractBallsList(
      data['last36ball'] ?? data['last_36_ball'] ?? data['last_balls'],
    );
    return _buildOverSummaries(balls, overText);
  }

  List<_OverSummary> _buildOverSummaries(
    List<String> allBalls,
    String overText,
  ) {
    final completedOvers = int.tryParse(overText.split('.').first.trim()) ?? 0;
    final currentBallsCount = _ballsBowledInCurrentOver(overText);
    final latestOverNumber = currentBallsCount > 0
        ? completedOvers + 1
        : completedOvers;

    if (allBalls.isEmpty) {
      return [
        _OverSummary(
          overNumber: latestOverNumber,
          balls: const [],
          runs: 0,
          legalCount: 0,
          isCurrent: true,
        ),
      ];
    }

    final summaries = <_OverSummary>[];
    var cursor = allBalls.length - 1;
    var overNumber = latestOverNumber;
    var isFirst = true;

    while (cursor >= 0) {
      final targetLegal = isFirst && currentBallsCount > 0
          ? currentBallsCount
          : 6;
      final group = <String>[];
      var legalCount = 0;

      while (cursor >= 0) {
        final token = allBalls[cursor].trim();
        cursor--;
        group.add(token);
        if (_isLegalBall(token)) {
          legalCount++;
          if (legalCount >= targetLegal) break;
        }
      }

      final chronological = group.reversed.toList();
      final totalRuns = chronological.fold<int>(
        0,
        (sum, ball) => sum + _ballRuns(ball),
      );
      summaries.add(
        _OverSummary(
          overNumber: overNumber > 0 ? overNumber : 0,
          balls: chronological,
          runs: totalRuns,
          legalCount: legalCount,
          isCurrent: isFirst,
        ),
      );

      overNumber--;
      isFirst = false;
    }

    return summaries.reversed.toList();
  }

  List<String> _yetToBatNames(dynamic raw) {
    if (raw is List) {
      return raw
          .map((item) {
            if (item is Map) {
              return (item['name'] ??
                      item['player_name'] ??
                      item['full_name'] ??
                      '')
                  .toString()
                  .trim();
            }
            return item?.toString().trim() ?? '';
          })
          .where((name) => name.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .split(',')
          .map((name) => name.trim())
          .where((name) => name.isNotEmpty)
          .toList();
    }
    return const [];
  }

  String _formatPartnership(Map<String, dynamic> data) {
    final nested = data['partnership'];
    if (nested is Map) {
      final runs = (nested['run'] ?? nested['runs'] ?? '').toString().trim();
      final balls = (nested['ball'] ?? nested['balls'] ?? '').toString().trim();
      if (runs.isNotEmpty || balls.isNotEmpty) {
        return '${runs.isEmpty ? '0' : runs} (${balls.isEmpty ? '0' : balls})';
      }
    } else if (nested is String && nested.trim().isNotEmpty) {
      return nested.trim();
    }
    final runs = _liveText('partnership_run', _liveText('s_run', '0'));
    final balls = _liveText('partnership_ball', _liveText('s_ball', '0'));
    return '$runs ($balls)';
  }

  String _formatLastWicket(Map<String, dynamic> wicket) {
    final player = (wicket['player'] ?? wicket['name'] ?? '').toString().trim();
    if (player.isEmpty) return '–';
    final runs = (wicket['run'] ?? wicket['runs'] ?? '').toString().trim();
    final balls = (wicket['ball'] ?? wicket['balls'] ?? '').toString().trim();
    if (runs.isEmpty && balls.isEmpty) return player;
    final shortName = player.split(RegExp(r'\s+')).first;
    final scorePart = runs.isEmpty ? '0' : runs;
    final ballPart = balls.isEmpty ? '' : ' ($balls)';
    return '$shortName $scorePart$ballPart';
  }

  String _formatShortToss(String toss) {
    final cleaned = toss.trim();
    if (cleaned.isEmpty) return '';
    return cleaned
        .replaceFirst(
          RegExp(r'\bhave\s+won\s+the\s+toss\s+and\s+have\s+', caseSensitive: false),
          '',
        )
        .replaceFirst(
          RegExp(r'\bwon\s+the\s+toss\s+and\s+', caseSensitive: false),
          '',
        )
        .replaceFirst(RegExp(r'\belected\s+to\s+', caseSensitive: false), 'opted to ')
        .trim();
  }

  List<double> _momentumPoints(Map<String, dynamic> data) {
    double? extractValue(dynamic entry) {
      if (entry is num) return entry.toDouble();
      if (entry is Map) {
        for (final key in const ['score', 'run', 'runs', 'prob', 'value']) {
          final raw = entry[key]?.toString().trim() ?? '';
          if (raw.isEmpty) continue;
          final leading = raw.split(RegExp(r'[/\-\s]')).first;
          final parsed = double.tryParse(leading);
          if (parsed != null) return parsed;
        }
      }
      if (entry is String) {
        final leading = entry.trim().split(RegExp(r'[/\-\s]')).first;
        return double.tryParse(leading);
      }
      return null;
    }

    final points = <double>[];
    for (final listKey in const ['s_history_1', 's_history_2']) {
      final list = data[listKey];
      if (list is! List) continue;
      for (final entry in list) {
        final value = extractValue(entry);
        if (value != null) points.add(value);
      }
    }
    return points;
  }

  Widget _liveTab() {
    if (_liveLoading && _liveData == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.appPrimary),
      );
    }
    if (_liveError && _liveData == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Unable to load live match data.'),
            TextButton(onPressed: _loadLiveMatch, child: const Text('Retry')),
          ],
        ),
      );
    }
    final data = _liveData ?? const <String, dynamic>{};
    final battingId = _liveText('batting_team');
    final teamAId = _liveText('team_a_id');
    final isTeamA = battingId.isEmpty ? true : battingId == teamAId;
    final battingShort = _liveText(
      isTeamA ? 'team_a_short' : 'team_b_short',
      _text(isTeamA ? 'team_a_short' : 'team_b_short'),
    );
    final score = _liveText(isTeamA ? 'team_a_scores' : 'team_b_scores');
    final over = _liveText(isTeamA ? 'team_a_over' : 'team_b_over');
    final wicket = _liveMap(data['lastwicket'] ?? data['last_wicket']);
    final batsmen = (data['batsman'] as List?)?.whereType<Map>().toList() ?? [];
    final bowler = _liveMap(
      data['bolwer'] ?? data['bowler'] ?? data['last_bolwer'],
    );
    final overSummaries = _extractOverSummaries(data, over);

    final latestUpdate = _liveText('first_circle');
    final normalizedUpdate = latestUpdate
        .toLowerCase()
        .replaceAll(RegExp(r'[!.,]'), '')
        .trim();
    final isBallStart = normalizedUpdate == 'ball';
    final isFourUpdate = normalizedUpdate == '4' || normalizedUpdate == 'four';
    final isSixUpdate = normalizedUpdate == '6' || normalizedUpdate == 'six';
    final showConfetti = isFourUpdate || isSixUpdate;
    final displayUpdate = normalizedUpdate == 'over'
        ? 'Over Complete'
        : isFourUpdate
        ? '4'
        : isSixUpdate
        ? '6'
        : latestUpdate;
    final isNumberUpdate = RegExp(r'^\d+$').hasMatch(displayUpdate);

    final tossRaw = _liveText('toss', _text('toss'));
    final tossShort = _formatShortToss(tossRaw);
    final favTeam = _liveText(
      'fav_team',
      _liveText(
        isTeamA ? 'team_b_short' : 'team_a_short',
        battingShort,
      ),
    );
    final probabilityMin = _liveText(
      'min_rate',
      _liveText('min_prob', _liveText('min_rate_1')),
    );
    final probabilityMax = _liveText(
      'max_rate',
      _liveText('max_prob', _liveText('max_rate_1')),
    );
    final currentInning = int.tryParse(_liveText('current_inning', '1')) ?? 1;
    final isSecondInning = currentInning == 2;
    final opponentShort = _liveText(
      isTeamA ? 'team_b_short' : 'team_a_short',
      _text(isTeamA ? 'team_b_short' : 'team_a_short'),
    );
    final opponentScore = _liveText(
      isTeamA ? 'team_b_scores' : 'team_a_scores',
    );
    final opponentOver = _liveText(isTeamA ? 'team_b_over' : 'team_a_over');
    final needRunBall = _liveText('need_run_ball', _text('need_run_ball'));
    final needMatch = RegExp(
      r'(\d+)\s*runs?\s*(?:in|from)\s*(\d+)\s*balls?',
      caseSensitive: false,
    ).firstMatch(needRunBall);

    int? parseLeadingInt(String raw) {
      final token = raw.trim().split(RegExp(r'[/\-\s]')).first;
      return int.tryParse(token);
    }

    final currentRunsInt = parseLeadingInt(score);
    final opponentRunsInt = parseLeadingInt(opponentScore);
    final rawTarget = _liveText('target', _liveText('target_score'));
    final targetInt =
        int.tryParse(rawTarget) ??
        (opponentRunsInt != null && opponentRunsInt > 0
            ? opponentRunsInt + 1
            : null);
    final target = rawTarget.isNotEmpty
        ? rawTarget
        : (targetInt?.toString() ?? '–');

    final rawRunsNeeded = _liveText(
      'run_need',
      _liveText('runs_needed', _liveText('need_run')),
    );
    final runsNeededInt =
        int.tryParse(rawRunsNeeded) ??
        int.tryParse(needMatch?.group(1) ?? '') ??
        (targetInt != null && currentRunsInt != null
            ? (targetInt - currentRunsInt).clamp(0, 99999)
            : null);
    final runsNeeded = rawRunsNeeded.isNotEmpty
        ? rawRunsNeeded
        : (runsNeededInt?.toString() ?? '–');

    final rawBallsRem = _liveText(
      'ball_rem',
      _liveText('balls_rem', _liveText('rem_ball')),
    );
    final ballsRemInt =
        int.tryParse(rawBallsRem) ?? int.tryParse(needMatch?.group(2) ?? '');
    final ballsRem = rawBallsRem.isNotEmpty
        ? rawBallsRem
        : (ballsRemInt?.toString() ?? '–');

    String validTestValue(String key) {
      final raw = _liveText(key, _text(key));
      if (raw.isEmpty) return '';
      if (const {'null', 'none', 'false', '0'}.contains(raw.toLowerCase())) {
        return '';
      }
      return raw;
    }

    final testDay = validTestValue('test_day');
    final testSession = validTestValue('test_session');
    final hasTestDaySession = testDay.isNotEmpty && testSession.isNotEmpty;
    final dayValue = testDay
        .replaceFirst(RegExp(r'^day\s+', caseSensitive: false), '')
        .trim();
    final sessionValue = testSession
        .replaceFirst(RegExp(r'^session\s+', caseSensitive: false), '')
        .trim();

    final runRate = _liveText('curr_rate', '–');
    final rawReqRate = _liveText(
      'rr_rate',
      _liveText('req_rate', _liveText('rrr')),
    );
    final reqRate = rawReqRate.isNotEmpty
        ? rawReqRate
        : (runsNeededInt != null && ballsRemInt != null && ballsRemInt > 0
              ? (runsNeededInt * 6 / ballsRemInt).toStringAsFixed(2)
              : '–');
    final sOvr = _liveText('s_ovr');
    final sMin = _liveText('s_min');
    final sMax = _liveText('s_max');
    final sOvrInt = int.tryParse(sOvr);
    final sMaxInt = int.tryParse(sMax);
    final hasSessionOver =
        sOvr.isNotEmpty &&
        sOvr != '0' &&
        ((sMin.isNotEmpty && sMin != '0') || (sMax.isNotEmpty && sMax != '0'));
    final currentCompletedOvers =
        int.tryParse(over.split('.').first.trim()) ?? 0;
    final currentBallsBowled =
        currentCompletedOvers * 6 + _ballsBowledInCurrentOver(over);
    final rawSessionRun = _liveText('s_run');
    final sessionRun = rawSessionRun.isNotEmpty
        ? rawSessionRun
        : (sMaxInt != null && currentRunsInt != null
              ? (sMaxInt - currentRunsInt).clamp(0, 99999).toString()
              : '–');
    final rawSessionBall = _liveText('s_ball');
    final sessionBall = rawSessionBall.isNotEmpty
        ? rawSessionBall
        : (sOvrInt != null && over.isNotEmpty
              ? (sOvrInt * 6 - currentBallsBowled).clamp(0, 99999).toString()
              : '–');

    final partnershipText = _formatPartnership(data);
    final lastWicketText = _formatLastWicket(wicket);
    final yetToBat = _yetToBatNames(data['yet_to_bet'] ?? data['yet_to_bat']);
    final momentumPoints = _momentumPoints(data);

    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: _loadLiveMatch,
      child: Container(
        color: const Color(0xFFF4F5F7),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 16),
          children: [
            // Hero Live Score Card
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFEBECEE), width: 1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 156,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Colors.black),
                          if (showConfetti)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: _ConfettiOverlay(
                                  key: ValueKey(
                                    'confetti-$displayUpdate-$over-$score',
                                  ),
                                ),
                              ),
                            ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                32,
                                20,
                                16,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 320,
                                  ),
                                  child: isBallStart
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const _RotatingBallIcon(size: 30),
                                            const SizedBox(width: 8),
                                            const Text(
                                              'Ball Start',
                                              style: TextStyle(
                                                color: Color(0xFFFFEE6A),
                                                fontSize: 30,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          displayUpdate,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          style: TextStyle(
                                            color: const Color(0xFFFFEE6A),
                                            fontSize: isNumberUpdate ? 40 : 30,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                          const Positioned(
                            right: 12,
                            top: 10,
                            child: _LiveBannerIndicator(),
                          ),
                          if (tossShort.isNotEmpty)
                            Align(
                              alignment: Alignment.topCenter,
                              child: _TossNotchBanner(text: tossShort),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              score.isEmpty && over.isEmpty
                                  ? battingShort
                                  : '$battingShort $score${over.isEmpty ? '' : ' ($over)'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (isSecondInning && opponentScore.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '$opponentShort $opponentScore${opponentOver.isEmpty ? '' : ' ($opponentOver)'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Horizontally Scrollable Overs Strip
            _livePanel(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              Row(
                children: [
                  Expanded(
                    child: ScrollConfiguration(
                      behavior: const _OversScrollBehavior(),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        child: Row(
                          children: [
                            for (var i = 0; i < overSummaries.length; i++) ...[
                              if (i > 0)
                                Container(
                                  width: 1,
                                  height: 22,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  color: const Color(0xFFDADDE2),
                                ),
                              _overSummaryItem(overSummaries[i], over.isEmpty),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: const Color(0xFFDADDE2),
                  ),
                  const Text(
                    'Overs',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF222222),
                    ),
                  ),
                  const Icon(Icons.arrow_right, fontWeight: FontWeight.w500,)
                ],
              ),
            ),

            // Run Rate Card (1st inning) / Chase Card (2nd inning)
            if (isSecondInning)
              _livePanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                Column(
                  children: [
                    if (hasTestDaySession)
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: _metricPair('Runs Needed: ', runsNeeded),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: _metricPair(
                                'Balls Rem: ',
                                ballsRem,
                                align: TextAlign.center,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text.rich(
                                TextSpan(
                                  text: 'Day ',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: Color(0xFF33363B),
                                  ),
                                  children: [
                                    TextSpan(
                                      text: dayValue,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1A1A1A),
                                      ),
                                    ),
                                    const TextSpan(text: ': Session '),
                                    TextSpan(
                                      text: sessionValue,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1A1A1A),
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: _metricPair('Runs Needed: ', runsNeeded),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: _metricPair(
                              'Balls Rem: ',
                              ballsRem,
                              align: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    const Divider(
                      height: 20,
                      thickness: 1,
                      color: Color(0xFFECEEF1),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _metricPair(
                            'CRR: ',
                            runRate,
                            align: TextAlign.left,
                          ),
                        ),
                        Expanded(
                          child: _metricPair(
                            'RRR: ',
                            reqRate,
                            align: TextAlign.center,
                          ),
                        ),
                        Expanded(
                          child: _metricPair(
                            'Target: ',
                            target,
                            align: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              _livePanel(
                Text(
                  'Run Rate: $runRate',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),

            // Win Probability Card
            _livePanel(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              Column(
                children: [
                  Row(
                    children: [
                      const Text(
                        'Win Probability',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.info_outline,
                        size: 17,
                        color: Color(0xFF7B7F86),
                      ),
                      const Spacer(),
                      if (favTeam.isNotEmpty) ...[
                        Text(
                          '$favTeam:',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF333333),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _oddsPill(_probabilityValue(probabilityMin)),
                      const SizedBox(width: 6),
                      _oddsPill(_probabilityValue(probabilityMax), red: true),
                    ],
                  ),
                  if (hasSessionOver) ...[
                    const Divider(
                      height: 18,
                      thickness: 1,
                      color: Color(0xFFECEEF1),
                    ),
                    Row(
                      children: [
                        Text(
                          '$sOvr Over Runs:',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1F1F1F),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _oddsPill(sMin.isEmpty ? '–' : sMin, red: true),
                        const SizedBox(width: 6),
                        _oddsPill(sMax.isEmpty ? '–' : sMax),
                        const Spacer(),
                        const Text(
                          'R x B',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1F1F1F),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _oddsPill(sessionRun, red: true),
                        const SizedBox(width: 6),
                        _oddsPill(sessionBall),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Active Batsmen & Bowler Card
            _livePanel(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
              radius: 12,
              Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _livePlayerCard(
                            i < batsmen.length
                                ? Map<String, dynamic>.from(batsmen[i])
                                : const {},
                            bowler: false,
                            showInitials: i == 1 && batsmen.length < 2,
                            isOnStrike:
                                i < batsmen.length &&
                                _isBatterOnStrike(
                                  Map<String, dynamic>.from(batsmen[i]),
                                  data,
                                ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Expanded(child: _livePlayerCard(bowler, bowler: true)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            text: "P'ship: ",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF757980),
                            ),
                            children: [
                              TextSpan(
                                text: partnershipText,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1A1A1A),
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text.rich(
                            TextSpan(
                              text: "L'Wkt: ",
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF757980),
                              ),
                              children: [
                                TextSpan(
                                  text: lastWicketText,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1A1A1A),
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Did not bat Card
            _livePanel(
              padding: EdgeInsets.zero,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: yetToBat.isEmpty
                        ? null
                        : () => setState(
                            () => _didNotBatExpanded = !_didNotBatExpanded,
                          ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Did not bat',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF1F1F1F),
                              ),
                            ),
                          ),
                          Icon(
                            _didNotBatExpanded
                                ? Icons.keyboard_arrow_down
                                : Icons.chevron_right,
                            size: 22,
                            color: const Color(0xFF666B73),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_didNotBatExpanded && yetToBat.isNotEmpty) ...[
                    const Divider(height: 1, color: Color(0xFFEBECEE)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: Text(
                        yetToBat.join(', '),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF44484E),
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Match Momentum Card
            _livePanel(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MATCH MOMENTUM',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF33363B),
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _MatchMomentumChart(points: momentumPoints),
                ],
              ),
            ),

            // UDRS Card
            _udrsCard(data),

            // Projected Score Card
            _projectedScoreCard(
              data,
              currentRuns: currentRunsInt,
              ballsBowled: currentBallsBowled,
              runRate: runRate,
            ),

            // 1st & 2nd Innings Session History Cards
            _inningsHistorySection(
              data,
              isTeamA: isTeamA,
              isSecondInning: isSecondInning,
            ),

            if (_liveLoading)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: LinearProgressIndicator(color: AppColors.appPrimary),
              ),
          ],
        ),
      ),
    );
  }

  Widget _inningsHistorySection(
    Map<String, dynamic> data, {
    required bool isTeamA,
    required bool isSecondInning,
  }) {
    final inning1Rows = _extractSessionHistory(
      data['s_history_1'] ?? data['session_history_1'] ?? data['inning_1'],
    );
    final inning2Rows = _extractSessionHistory(
      data['s_history_2'] ?? data['session_history_2'] ?? data['inning_2'],
    );
    if (inning1Rows.isEmpty && inning2Rows.isEmpty) {
      return const SizedBox.shrink();
    }

    final inning1Side = isSecondInning
        ? (isTeamA ? 'team_b' : 'team_a')
        : (isTeamA ? 'team_a' : 'team_b');
    final inning2Side = inning1Side == 'team_a' ? 'team_b' : 'team_a';

    return Column(
      children: [
        if (inning1Rows.isNotEmpty)
          _inningsHistoryCard(
            title:
                '${_liveText('${inning1Side}_short', _text('${inning1Side}_short', 'TEAM'))} - 1st Innings',
            imageUrl: _liveText(
              '${inning1Side}_img',
              _text('${inning1Side}_img'),
            ),
            rows: inning1Rows,
            expanded: _inning1Expanded,
            onToggle: () =>
                setState(() => _inning1Expanded = !_inning1Expanded),
          ),
        if (inning2Rows.isNotEmpty)
          _inningsHistoryCard(
            title:
                '${_liveText('${inning2Side}_short', _text('${inning2Side}_short', 'TEAM'))} - 2nd Innings',
            imageUrl: _liveText(
              '${inning2Side}_img',
              _text('${inning2Side}_img'),
            ),
            rows: inning2Rows,
            expanded: _inning2Expanded,
            onToggle: () =>
                setState(() => _inning2Expanded = !_inning2Expanded),
          ),
      ],
    );
  }

  List<_SessionHistoryRow> _extractSessionHistory(dynamic raw) {
    if (raw is! List) return const [];
    final rows = <_SessionHistoryRow>[];

    String pick(Map item, List<String> keys) {
      for (final key in keys) {
        final value = item[key]?.toString().trim() ?? '';
        if (value.isNotEmpty && value.toLowerCase() != 'null') return value;
      }
      return '';
    }

    for (final entry in raw) {
      if (entry is! Map) continue;
      final over = pick(entry, const ['over', 's_ovr', 'ovr']);
      final sMin = pick(entry, const [
        's_min',
        'min',
        'min_score',
        'open_min',
        'o_min',
      ]);
      final sMax = pick(entry, const [
        's_max',
        'max',
        'max_score',
        'open_max',
        'o_max',
      ]);
      final directRange = pick(entry, const [
        'session',
        'open',
        'range',
        'run_range',
      ]);
      final sessionRange = directRange.isNotEmpty
          ? directRange
          : (sMin.isNotEmpty && sMax.isNotEmpty)
          ? '$sMin-$sMax'
          : (sMin.isNotEmpty ? sMin : (sMax.isNotEmpty ? sMax : '-'));

      final rawScore = pick(entry, const [
        'score',
        'actual_score',
        'actual',
        'runs',
        'run',
      ]);
      final score = rawScore.isEmpty ? '-' : rawScore;

      // Determine pass/fail indicator from explicit flag or by comparing score vs session min
      bool? passed;
      final rawStatus = pick(entry, const [
        'pass',
        'is_pass',
        'is_passed',
        'status',
        'result',
      ]).toLowerCase();
      if (const {'1', 'true', 'pass', 'passed', 'yes', 'win', 'won'}
          .contains(rawStatus)) {
        passed = true;
      } else if (const {'0', 'false', 'fail', 'failed', 'no', 'loss', 'lost'}
          .contains(rawStatus)) {
        passed = false;
      } else if (score != '-') {
        final actualRuns = int.tryParse(
          score.split(RegExp(r'[/\-\s]')).first,
        );
        final minTarget = int.tryParse(
          (sMin.isNotEmpty
                  ? sMin
                  : sessionRange.split(RegExp(r'[\-\s]')).first)
              .trim(),
        );
        if (actualRuns != null && minTarget != null) {
          passed = actualRuns >= minTarget;
        }
      }

      final favTeam = pick(entry, const ['fav_team', 'team', 'fav']);
      final minRate = pick(entry, const ['min_rate', 'm_min', 'rate_min']);
      final maxRate = pick(entry, const ['max_rate', 'm_max', 'rate_max']);
      final directOdds = pick(entry, const ['odds', 'rate', 'm_rate']);
      String oddsText = '-';
      if (directOdds.isNotEmpty) {
        oddsText = favTeam.isNotEmpty ? '$favTeam $directOdds' : directOdds;
      } else if (minRate.isNotEmpty || maxRate.isNotEmpty) {
        final formattedMin = minRate.isEmpty ? '' : _probabilityValue(minRate);
        final formattedMax = maxRate.isEmpty ? '' : _probabilityValue(maxRate);
        final ratePart = formattedMin.isNotEmpty && formattedMax.isNotEmpty
            ? '$formattedMin-$formattedMax'
            : (formattedMin.isNotEmpty ? formattedMin : formattedMax);
        oddsText = favTeam.isNotEmpty ? '$favTeam $ratePart' : ratePart;
      }

      rows.add(
        _SessionHistoryRow(
          over: over.isEmpty ? '-' : over,
          sessionRange: sessionRange,
          score: score,
          passed: passed,
          oddsText: oddsText,
        ),
      );
    }

    return rows;
  }

  Widget _inningsHistoryCard({
    required String title,
    required String imageUrl,
    required List<_SessionHistoryRow> rows,
    required bool expanded,
    required VoidCallback onToggle,
  }) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFEBECEE), width: 1),
      borderRadius: BorderRadius.circular(12),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Container(
              color: const Color(0xFFF6F7F9),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE9EBEE),
                      shape: BoxShape.circle,
                    ),
                    child: ClipOval(
                      child: imageUrl.startsWith('http')
                          ? Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                    Icons.sports_cricket,
                                    size: 13,
                                    color: Color(0xFF7B7F86),
                                  ),
                            )
                          : const Icon(
                              Icons.sports_cricket,
                              size: 13,
                              color: Color(0xFF7B7F86),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: const Color(0xFF555A60),
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            for (var i = 0; i < rows.length; i++) ...[
              const Divider(height: 1, thickness: 1, color: Color(0xFFECEEF1)),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 34,
                      child: Text(
                        rows[i].over,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        rows[i].sessionRange,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              rows[i].score,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF1A1A1A),
                              ),
                            ),
                          ),
                          if (rows[i].passed != null &&
                              rows[i].score != '-') ...[
                            const SizedBox(width: 5),
                            Icon(
                              rows[i].passed!
                                  ? Icons.check_rounded
                                  : Icons.close_rounded,
                              size: 14,
                              color: rows[i].passed!
                                  ? const Color(0xFF1B8F4E)
                                  : const Color(0xFFD94B38),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        rows[i].oddsText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1A1A1A),
                        ),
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

  _TeamDrs _extractTeamDrs(Map<String, dynamic> data, String side) {
    final isTeamA = side == 'team_a';
    final shortName = _liveText(
      '${side}_short',
      _text('${side}_short', isTeamA ? 'TEAM A' : 'TEAM B'),
    );
    final imageUrl = _liveText('${side}_img', _text('${side}_img'));
    final teamId = _liveText('${side}_id', _text('${side}_id'));

    Map<String, dynamic>? drsMap;
    final direct = data['${side}_drs'] ?? data['${side}_udrs'];
    if (direct is Map) {
      drsMap = Map<String, dynamic>.from(direct);
    } else {
      final parent = data['drs'] ?? data['udrs'];
      if (parent is Map) {
        final nested =
            parent[side] ??
            parent[isTeamA ? 'teamA' : 'teamB'] ??
            parent[teamId];
        if (nested is Map) {
          drsMap = Map<String, dynamic>.from(nested);
        }
      } else if (parent is List) {
        final idx = isTeamA ? 0 : 1;
        if (idx < parent.length && parent[idx] is Map) {
          drsMap = Map<String, dynamic>.from(parent[idx] as Map);
        }
      }
    }

    String pick(List<String> mapKeys, List<String> flatKeys, String fallback) {
      if (drsMap != null) {
        for (final key in mapKeys) {
          final value = drsMap[key]?.toString().trim() ?? '';
          if (value.isNotEmpty) return value;
        }
      }
      for (final key in flatKeys) {
        final value = data[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return fallback;
    }

    final suffix = isTeamA ? 'a' : 'b';
    final left = pick(
      const ['left', 'remaining', 'remain', 'available', 'total'],
      [
        '${side}_drs_left',
        '${side}_review_left',
        'drs_left_$suffix',
        'review_left_$suffix',
      ],
      '–',
    );
    final pass = pick(
      const ['pass', 'passed', 'success', 'successful', 'won'],
      [
        '${side}_drs_pass',
        '${side}_review_pass',
        'drs_pass_$suffix',
        'review_pass_$suffix',
      ],
      drsMap != null ? '0' : '–',
    );
    final fail = pick(
      const ['fail', 'failed', 'unsuccessful', 'lost'],
      [
        '${side}_drs_fail',
        '${side}_review_fail',
        'drs_fail_$suffix',
        'review_fail_$suffix',
      ],
      drsMap != null ? '0' : '–',
    );

    return _TeamDrs(
      shortName: shortName,
      imageUrl: imageUrl,
      left: left,
      pass: pass,
      fail: fail,
    );
  }

  Widget _udrsCard(Map<String, dynamic> data) {
    final teamA = _extractTeamDrs(data, 'team_a');
    final teamB = _extractTeamDrs(data, 'team_b');

    return _livePanel(
      padding: const EdgeInsets.all(14),
      radius: 12,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFDECEC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.gavel_rounded,
                  size: 19,
                  color: Color(0xFFDC4C3E),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'UDRS',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      'Decision reviews by team',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF6B7077),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFECEEF1), width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Column(
                children: [
                  Container(
                    height: 36,
                    color: const Color(0xFFF8F9FB),
                    child: const Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: EdgeInsets.only(left: 12),
                            child: Text(
                              'TEAM',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF5F6368),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: Color(0xFFECEEF1),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              'LEFT',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF5F6368),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: Color(0xFFECEEF1),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              'PASS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF5F6368),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: Color(0xFFECEEF1),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              'FAIL',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF5F6368),
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFECEEF1),
                  ),
                  _udrsTeamRow(teamA),
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFECEEF1),
                  ),
                  _udrsTeamRow(teamB),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _udrsTeamRow(_TeamDrs team) => SizedBox(
    height: 52,
    child: Row(
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F2F4),
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(
                    child: team.imageUrl.startsWith('http')
                        ? Image.network(
                            team.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.sports_cricket,
                                  size: 14,
                                  color: Color(0xFF7B7F86),
                                ),
                          )
                        : const Icon(
                            Icons.sports_cricket,
                            size: 14,
                            color: Color(0xFF7B7F86),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    team.shortName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const VerticalDivider(
          width: 1,
          thickness: 1,
          color: Color(0xFFECEEF1),
        ),
        Expanded(
          child: Center(
            child: _udrsStatusPill(
              text: team.left,
              bgColor: const Color(0xFFFDECE8),
              fgColor: const Color(0xFFD94B38),
            ),
          ),
        ),
        const VerticalDivider(
          width: 1,
          thickness: 1,
          color: Color(0xFFECEEF1),
        ),
        Expanded(
          child: Center(
            child: _udrsStatusPill(
              text: team.pass,
              icon: Icons.check_rounded,
              bgColor: const Color(0xFFE7F7EE),
              fgColor: const Color(0xFF1B8F4E),
            ),
          ),
        ),
        const VerticalDivider(
          width: 1,
          thickness: 1,
          color: Color(0xFFECEEF1),
        ),
        Expanded(
          child: Center(
            child: _udrsStatusPill(
              text: team.fail,
              icon: Icons.close_rounded,
              bgColor: const Color(0xFFFDECEF),
              fgColor: const Color(0xFFD94B38),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _udrsStatusPill({
    required String text,
    IconData? icon,
    required Color bgColor,
    required Color fgColor,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 3),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: fgColor,
          ),
        ),
      ],
    ),
  );

  Widget _projectedScoreCard(
    Map<String, dynamic> data, {
    required int? currentRuns,
    required int ballsBowled,
    required String runRate,
  }) {
    final matchType = _liveText('match_type', _text('match_type')).toLowerCase();
    final rawTotalOvers = _liveText(
      'max_over',
      _liveText('total_overs', _text('max_over')),
    );
    final totalOvers =
        int.tryParse(rawTotalOvers) ??
        (matchType.contains('odi')
            ? 50
            : matchType.contains('t10')
            ? 10
            : 20);
    final ballsRemaining = (totalOvers * 6 - ballsBowled).clamp(0, 9999);

    final crr =
        double.tryParse(runRate) ??
        (ballsBowled > 0 && currentRuns != null
            ? currentRuns * 6 / ballsBowled
            : null);
    final baseRate = crr != null ? crr.floor() : 6;

    String formatRate(String raw, double fallback) {
      if (raw.isNotEmpty) return raw;
      return fallback == fallback.roundToDouble()
          ? fallback.toInt().toString()
          : fallback.toStringAsFixed(2);
    }

    String projectScore(String raw, double? rate) {
      if (raw.isNotEmpty) return raw;
      if (currentRuns == null || rate == null) return '–';
      return (currentRuns + (rate * ballsRemaining / 6)).round().toString();
    }

    final rawRate1 = _liveText('cur_rate_1');
    final rawRate2 = _liveText('cur_rate_2');
    final rawRate3 = _liveText('cur_rate_3');
    final rate1Val = double.tryParse(rawRate1) ?? baseRate.toDouble();
    final rate2Val = double.tryParse(rawRate2) ?? (baseRate + 1).toDouble();
    final rate3Val = double.tryParse(rawRate3) ?? (baseRate + 2).toDouble();

    final columns = [
      (
        rate: crr != null ? crr.toStringAsFixed(2) : runRate,
        score: projectScore(_liveText('cur_rate_score'), crr),
        isCrr: true,
      ),
      (
        rate: formatRate(rawRate1, rate1Val),
        score: projectScore(_liveText('cur_rate_1_score'), rate1Val),
        isCrr: false,
      ),
      (
        rate: formatRate(rawRate2, rate2Val),
        score: projectScore(_liveText('cur_rate_2_score'), rate2Val),
        isCrr: false,
      ),
      (
        rate: formatRate(rawRate3, rate3Val),
        score: projectScore(_liveText('cur_rate_3_score'), rate3Val),
        isCrr: false,
      ),
    ];

    return _livePanel(
      padding: const EdgeInsets.all(14),
      radius: 12,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.trending_up_rounded,
                size: 19,
                color: Color(0xFFDC4C3E),
              ),
              SizedBox(width: 8),
              Text(
                'Projected Score',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A1A1A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                width: 84,
                child: Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Run Rate',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF6B7077),
                    ),
                  ),
                ),
              ),
              for (final col in columns)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 46),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: col.isCrr
                              ? const Color(0xFFFDECE8)
                              : const Color(0xFFEEF0F3),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          col.rate,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: col.isCrr
                                ? const Color(0xFFD94B38)
                                : const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      if (col.isCrr) ...[
                        const SizedBox(height: 3),
                        const Text(
                          'CRR',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFD94B38),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
          const Divider(height: 20, thickness: 1, color: Color(0xFFECEEF1)),
          Row(
            children: [
              SizedBox(
                width: 84,
                child: Text(
                  '$totalOvers Overs',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              ),
              for (final col in columns)
                Expanded(
                  child: Text(
                    col.score,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: col.isCrr
                          ? const Color(0xFFD94B38)
                          : const Color(0xFF1A1A1A),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricPair(
    String label,
    String value, {
    TextAlign align = TextAlign.left,
  }) => Text.rich(
    TextSpan(
      text: label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: Color(0xFF33363B),
      ),
      children: [
        TextSpan(
          text: value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF1A1A1A),
          ),
        ),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: align,
  );

  Widget _overSummaryItem(_OverSummary summary, bool overMissing) {
    final overLabel = overMissing && summary.overNumber == 0
        ? '–'
        : summary.overNumber.toString();
    final emptySlots = summary.isCurrent
        ? (6 - summary.legalCount).clamp(0, 6)
        : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Over $overLabel',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF222222),
          ),
        ),
        const SizedBox(width: 8),
        for (final ball in summary.balls)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: _overBallCircle(ball),
          ),
        for (var i = 0; i < emptySlots; i++)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: _overBallCircle(''),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 2),
          child: Text(
            '= ${summary.runs}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF222222),
            ),
          ),
        ),
      ],
    );
  }

  Widget _overBallCircle(String rawBall) {
    final token = rawBall.trim().toUpperCase();
    final isEmpty = token.isEmpty;
    final isWicket = token == 'W' || token.contains('OUT');
    final isFour = token == '4';
    final isSix = token == '6';
    final isSingleToTriple = token == '1' || token == '2' || token == '3';
    final bgColor = isWicket
        ? AppColors.ballWicket
        : isFour
        ? AppColors.ballFour
        : isSix
        ? AppColors.ballSix
        : isSingleToTriple
        ? AppColors.ballRun
        : Colors.white;
    final hasSolidFill = isWicket || isFour || isSix || isSingleToTriple;

    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
        border: hasSolidFill
            ? null
            : Border.all(
                color: isEmpty
                    ? const Color(0xFF4A4E54)
                    : const Color(0xFF9EA4AC),
                width: 1,
              ),
      ),
      child: isEmpty
          ? null
          : Text(
              token,
              style: TextStyle(
                fontSize: token.length > 2 ? 8 : 11,
                fontWeight: FontWeight.w600,
                color: hasSolidFill ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
    );
  }

  String _probabilityValue(String value) {
    final number = double.tryParse(value);
    if (number == null) return value.isEmpty ? '–' : value;
    if (number >= 1 && number < 10) {
      return ((number - 1) * 100).round().toString();
    }
    if (number > 0 && number < 1) {
      return (number * 100).round().toString();
    }
    return number.round().toString();
  }

  Widget _oddsPill(String value, {bool red = false}) => Container(
    constraints: const BoxConstraints(minWidth: 38),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: red ? const Color(0xFFE45740) : const Color(0xFF439A46),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      value,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  bool _isTruthyFlag(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value == 1;
    final text = value.toString().trim().toLowerCase();
    return text == '1' || text == 'true' || text == 'yes';
  }

  bool _isBatterOnStrike(
    Map<String, dynamic> player,
    Map<String, dynamic> data,
  ) {
    final name = (player['name'] ?? '').toString().trim();
    if (name.isEmpty || name == '–' || name == '-') return false;

    for (final key in const [
      'strike_status',
      'strikeend',
      'strike_end',
      'on_strike',
      'is_striker',
      'strike',
    ]) {
      final value = player[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return _isTruthyFlag(value);
      }
    }

    if (name.endsWith('*') || name.startsWith('*')) return true;

    final strikeRef =
        (data['strikeend'] ??
                data['strike_end'] ??
                data['striker'] ??
                data['on_strike'] ??
                '')
            .toString()
            .trim()
            .toLowerCase();
    if (strikeRef.isNotEmpty) {
      final playerId = (player['player_id'] ?? player['id'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final playerName = name.toLowerCase();
      return (playerId.isNotEmpty && strikeRef == playerId) ||
          strikeRef == playerName;
    }

    return false;
  }

  Widget _livePlayerCard(
    Map<String, dynamic> player, {
    required bool bowler,
    bool showInitials = false,
    bool isOnStrike = false,
  }) {
    final rawName = (player['name'] ?? '').toString().trim();
    final isEmptySlot = rawName.isEmpty || rawName == '–' || rawName == '-';
    final name = isEmptySlot ? '-' : rawName;
    final highlight = !bowler && !isEmptySlot && isOnStrike;
    final imageUrl = (player['img'] ?? '').toString().trim();

    final run = (player['run'] ?? player['runs'] ?? '0').toString();
    final ball = (player['ball'] ?? player['balls'] ?? '0').toString();
    final wicket = (player['wicket'] ?? player['wickets'] ?? '0').toString();
    final fours = (player['fours'] ?? player['four'] ?? '0').toString();
    final sixes = (player['sixes'] ?? player['six'] ?? '0').toString();
    final parsedRuns = int.tryParse(run) ?? 0;
    final parsedBalls = int.tryParse(ball) ?? 0;
    final rawSr = (player['strike_rate'] ?? player['sr'] ?? '').toString().trim();
    final sr = rawSr.isNotEmpty
        ? rawSr
        : parsedBalls > 0
        ? (parsedRuns * 100 / parsedBalls).toStringAsFixed(2)
        : '0';
    final overs = (player['over'] ?? player['overs'] ?? '0').toString();
    final maidens = (player['maiden'] ?? player['maidens'] ?? '0').toString();
    final econ = (player['economy'] ?? player['econ'] ?? '0').toString();

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 22),
          padding: const EdgeInsets.fromLTRB(4, 28, 4, 8),
          decoration: BoxDecoration(
            color: highlight
                ? AppColors.appPrimary.withValues(alpha: 0.06)
                : const Color(0xFFF6F7F9),
            border: Border.all(
              color: highlight ? AppColors.appPrimary : const Color(0xFFECEEF1),
              width: highlight ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
                  color: highlight
                      ? AppColors.appPrimary
                      : const Color(0xFF4A4E54),
                ),
              ),
              const SizedBox(height: 3),
              if (bowler)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$run-$wicket',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SvgPicture.asset(
                      'assets/icons/ball.svg',
                      width: 13,
                      height: 13,
                    ),
                  ],
                )
              else
                Text(
                  '$run ($ball)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              const SizedBox(height: 6),
              Divider(
                height: 1,
                thickness: 1,
                color: highlight
                    ? AppColors.appPrimary.withValues(alpha: 0.2)
                    : const Color(0xFFE5E7EB),
              ),
              const SizedBox(height: 6),
              Row(
                children: bowler
                    ? [
                        _playerMiniStat('O', overs),
                        _playerMiniStat('M', maidens),
                        _playerMiniStat('Econ', econ),
                      ]
                    : [
                        _playerMiniStat('4S', fours),
                        _playerMiniStat('6S', sixes),
                        _playerMiniStat('SR', sr),
                      ],
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          child: Container(
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: highlight
                  ? Border.all(color: AppColors.appPrimary, width: 1.5)
                  : null,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: ClipOval(
              child: imageUrl.startsWith('http')
                  ? Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _avatarFallback(showInitials),
                    )
                  : _avatarFallback(showInitials),
            ),
          ),
        ),
      ],
    );
  }

  Widget _avatarFallback(bool showInitials) => ColoredBox(
    color: const Color(0xFFEBECEE),
    child: Center(
      child: showInitials
          ? const Text(
              'CC',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF555A60),
              ),
            )
          : const Icon(Icons.person, size: 22, color: Color(0xFF6B7077)),
    ),
  );

  Widget _playerMiniStat(String label, String value) => Expanded(
    child: Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF6B7077),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1A1A),
            ),
          ),
        ),
      ],
    ),
  );

  bool get _isLive {
    final status = _text('match_status').toLowerCase();
    return widget.isLiveMatch ||
        status.contains('live') ||
        status.contains('in progress') ||
        status.contains('stumps');
  }

  int get _squadTabIndex => _isLive ? 2 : 1;

  int get _commentaryTabIndex => _isLive ? 3 : 2;

  Future<void> _loadCommentary({bool force = false}) async {
    if (_commentaryLoading || (!force && _commentaryRequested)) return;
    if (!mounted) return;
    setState(() {
      _commentaryLoading = true;
      _commentaryError = false;
      _commentaryRequested = true;
    });
    try {
      final data = await ApiService().fetchCommentary(widget.matchId);
      if (!mounted) return;
      final sortedInnings = _sortedInningKeys(data);
      setState(() {
        _commentaryData = data;
        _commentaryLoading = false;
        if (sortedInnings.isNotEmpty) {
          if (_selectedCommentaryInning == null ||
              !data.containsKey(_selectedCommentaryInning)) {
            _selectedCommentaryInning = sortedInnings.last;
          }
        } else {
          _selectedCommentaryInning = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _commentaryLoading = false;
        _commentaryError = true;
      });
      debugPrint('Unable to load commentary: $error');
    }
  }

  List<String> _sortedInningKeys(Map<String, dynamic> data) {
    int inningNum(String key) =>
        int.tryParse(RegExp(r'\d+').firstMatch(key)?.group(0) ?? '') ?? 0;

    final keys = data.keys
        .where((key) => data[key] is Map && (data[key] as Map).isNotEmpty)
        .toList();
    keys.sort((a, b) => inningNum(a).compareTo(inningNum(b)));
    return keys;
  }

  String _inningTabLabel(String rawKey) {
    final number =
        int.tryParse(RegExp(r'\d+').firstMatch(rawKey)?.group(0) ?? '') ?? 0;
    switch (number) {
      case 1:
        return '1st Innings';
      case 2:
        return '2nd Innings';
      case 3:
        return '3rd Innings';
      case 4:
        return '4th Innings';
      default:
        return rawKey;
    }
  }

  List<_CommentaryOver> _parseCommentaryOvers(dynamic rawInning) {
    if (rawInning is! Map) return const [];
    final overs = <_CommentaryOver>[];
    rawInning.forEach((key, value) {
      final overKey = key.toString();
      final overNumber =
          int.tryParse(RegExp(r'\d+').firstMatch(overKey)?.group(0) ?? '') ?? 0;
      if (value is! List || value.isEmpty) return;
      final balls = <_CommentaryBall>[];
      for (final item in value) {
        if (item is! Map) continue;
        final ball = _CommentaryBall.fromJson(Map<String, dynamic>.from(item));
        if (ball.type == 1 || ball.title.isNotEmpty || ball.overs.isNotEmpty) {
          balls.add(ball);
        }
      }
      if (balls.isEmpty) return;
      balls.sort((a, b) => b.sortValue.compareTo(a.sortValue));
      overs.add(_CommentaryOver(overNumber: overNumber, balls: balls));
    });
    overs.sort((a, b) => b.overNumber.compareTo(a.overNumber));
    return overs;
  }

  Widget _commentaryTab() {
    final data = _commentaryData ?? const <String, dynamic>{};
    final inningKeys = _sortedInningKeys(data);
    final activeInning =
        _selectedCommentaryInning != null &&
            inningKeys.contains(_selectedCommentaryInning)
        ? _selectedCommentaryInning!
        : (inningKeys.isNotEmpty ? inningKeys.last : '');
    final overs = activeInning.isEmpty
        ? const <_CommentaryOver>[]
        : _parseCommentaryOvers(data[activeInning]);
    final latestInningKey = inningKeys.isNotEmpty ? inningKeys.last : '';
    final isViewingLatestInning =
        activeInning.isNotEmpty && activeInning == latestInningKey;

    Widget body;
    if (_commentaryLoading && _commentaryData == null) {
      body = const Center(
        child: CircularProgressIndicator(color: AppColors.appPrimary),
      );
    } else if (_commentaryError && _commentaryData == null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Unable to load commentary.'),
            TextButton(
              onPressed: () => _loadCommentary(force: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    } else if (inningKeys.isEmpty || overs.isEmpty) {
      body = RefreshIndicator(
        color: AppColors.appPrimary,
        onRefresh: () => _loadCommentary(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Center(
              child: Text(
                'Commentary is not available for this match.',
                style: TextStyle(color: AppColors.secondary),
              ),
            ),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        color: AppColors.appPrimary,
        onRefresh: () => _loadCommentary(force: true),
        child: ColoredBox(
          color: const Color(0xFFF4F5F7),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 20),
            itemCount: overs.length,
            itemBuilder: (context, index) {
              final over = overs[index];
              final showLiveSummary =
                  isViewingLatestInning &&
                  index == 0 &&
                  _liveData != null &&
                  _liveData!.isNotEmpty;
              return _commentaryOverCard(
                over,
                showLiveSummary: showLiveSummary,
              );
            },
          ),
        ),
      );
    }

    return Column(
      children: [
        // Team header bar matching the commentary design
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenEdges,
            vertical: 10,
          ),
          child: Row(
            children: [
              _squadTeamAvatar('team_a_img'),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _text('team_a_short', 'TEAM A'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.swap_horiz,
                  size: 18,
                  color: AppColors.secondary,
                ),
              ),
              Expanded(
                child: Text(
                  _text('team_b_short', 'TEAM B'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _squadTeamAvatar('team_b_img'),
            ],
          ),
        ),
        if (inningKeys.isNotEmpty)
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFF0F1F3)),
                bottom: BorderSide(color: Color(0xFFE5E7EB)),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: MediaQuery.of(context).size.width,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final key in inningKeys)
                      _commentaryInningTab(
                        label: _inningTabLabel(key),
                        selected: key == activeInning,
                        onTap: () =>
                            setState(() => _selectedCommentaryInning = key),
                      ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(child: body),
      ],
    );
  }

  Widget _commentaryInningTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: selected ? const Color(0xFF1A1A1A) : Colors.transparent,
            width: 2.5,
          ),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? const Color(0xFF1A1A1A) : AppColors.secondary,
        ),
      ),
    ),
  );

  Widget _commentaryOverCard(
    _CommentaryOver over, {
    required bool showLiveSummary,
  }) {
    final headerText = over.isComplete
        ? 'END OF OVER : ${over.overNumber}'
        : 'OVER : ${over.overNumber}';
    final runsLabel = '${over.totalRuns} ${over.totalRuns == 1 ? 'run' : 'runs'}';
    final stripBalls = over.chronologicalBalls;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFEBECEE), width: 1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  headerText,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A1A),
                    letterSpacing: 0.2,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDEEEE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    runsLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.result,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final ball in stripBalls)
                  _commentaryBallBadge(ball, size: 28),
              ],
            ),
          ),
          if (showLiveSummary) _commentaryLiveSummaryBox(),
          const Divider(height: 1, thickness: 1, color: Color(0xFFECEEF1)),
          for (var i = 0; i < over.balls.length; i++) ...[
            if (i > 0 &&
                _commentaryHighlightColor(over.balls[i]) == null &&
                _commentaryHighlightColor(over.balls[i - 1]) == null)
              const Divider(
                height: 1,
                thickness: 1,
                indent: 14,
                endIndent: 14,
                color: Color(0xFFF0F1F3),
              ),
            _commentaryBallRow(over.balls[i]),
          ],
        ],
      ),
    );
  }

  Widget _commentaryLiveSummaryBox() {
    final data = _liveData ?? const <String, dynamic>{};
    final battingId = _liveText('batting_team');
    final teamAId = _liveText('team_a_id');
    final isTeamA = battingId.isEmpty ? true : battingId == teamAId;
    final teamShort = _liveText(
      isTeamA ? 'team_a_short' : 'team_b_short',
      _text(isTeamA ? 'team_a_short' : 'team_b_short'),
    );
    final rawScore = _liveText(isTeamA ? 'team_a_scores' : 'team_b_scores');
    final displayScore = rawScore.replaceAll('-', '/');
    final batsmen = (data['batsman'] as List?)?.whereType<Map>().toList() ?? [];
    final bowler = _liveMap(
      data['bolwer'] ?? data['bowler'] ?? data['last_bolwer'],
    );
    if (displayScore.isEmpty && batsmen.isEmpty && bowler.isEmpty) {
      return const SizedBox.shrink();
    }

    String playerValue(Map p, List<String> keys, [String fallback = '0']) {
      for (final key in keys) {
        final v = p[key]?.toString().trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      return fallback;
    }

    String bowlerShortName(String full) {
      final parts = full.trim().split(RegExp(r'\s+'));
      return parts.isEmpty ? full : parts.last;
    }

    final bowlerName = playerValue(bowler, ['name', 'player_name'], '');
    final bowlerFigures = bowler.isEmpty
        ? ''
        : '${playerValue(bowler, ['over', 'overs'])}-${playerValue(bowler, ['maiden', 'maidens'])}-${playerValue(bowler, ['run', 'runs'])}-${playerValue(bowler, ['wicket', 'wickets'])}';

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFF0F1F3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 68),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFBECEC),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    displayScore.isEmpty ? '–' : displayScore,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    teamShort,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            for (var i = 0; i < 2; i++)
              Expanded(
                child: i < batsmen.length
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${playerValue(batsmen[i], ['run', 'runs'])} (${playerValue(batsmen[i], ['ball', 'balls'])})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1A1A1A),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              playerValue(
                                batsmen[i],
                                ['name', 'player_name'],
                                '',
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.secondary,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            if (bowlerFigures.isNotEmpty) ...[
              const VerticalDivider(
                width: 12,
                thickness: 1,
                indent: 4,
                endIndent: 4,
                color: Color(0xFFE5E7EB),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          bowlerFigures,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        bowlerShortName(bowlerName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color? _commentaryHighlightColor(_CommentaryBall ball) {
    if (ball.isWicket) return AppColors.result;
    final upper = ball.badgeLabel.toUpperCase();
    if (upper == '4') return AppColors.ballFour;
    if (upper == '6') return AppColors.ballSix;
    return null;
  }

  Widget _commentaryBallBadge(_CommentaryBall ball, {double size = 30}) {
    final label = ball.badgeLabel;
    final upper = label.toUpperCase();
    final isWicket = ball.isWicket;
    final isFour = !isWicket && upper == '4';
    final isSix = !isWicket && upper == '6';
    final isExtra =
        !isWicket &&
        (upper.contains('WD') ||
            upper.contains('NB') ||
            upper.contains('LB') ||
            upper == 'B');

    final bgColor = isWicket
        ? AppColors.result
        : isFour
        ? AppColors.ballFour
        : isSix
        ? AppColors.ballSix
        : isExtra
        ? const Color(0xFFFFF3E0)
        : const Color(0xFFEFF0F2);

    final fgColor = (isWicket || isFour || isSix)
        ? Colors.white
        : isExtra
        ? const Color(0xFFB26A00)
        : const Color(0xFF1A1A1A);

    final isWideLabel = label.length > 2;

    return Container(
      constraints: BoxConstraints(
        minWidth: size,
        minHeight: size,
      ),
      width: isWideLabel ? null : size,
      height: size,
      padding: isWideLabel
          ? const EdgeInsets.symmetric(horizontal: 6)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size / 2),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: label == '•'
              ? size * 0.56
              : isWideLabel
              ? size * 0.34
              : size * 0.42,
          fontWeight: FontWeight.w600,
          color: fgColor,
          height: 1,
        ),
      ),
    );
  }

  Widget _commentaryBallRow(_CommentaryBall ball) {
    final highlightColor = _commentaryHighlightColor(ball);
    final isHighlighted = highlightColor != null;

    return Container(
      margin: isHighlighted
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
          : EdgeInsets.zero,
      padding: EdgeInsets.symmetric(
        horizontal: isHighlighted ? 10 : 14,
        vertical: 12,
      ),
      decoration: isHighlighted
          ? BoxDecoration(
              color: highlightColor.withValues(alpha: 0.2),
              border: Border.all(color: highlightColor, width: 1),
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                _commentaryBallBadge(ball, size: 32),
                if (ball.overs.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    ball.overs,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ball.title.isNotEmpty)
                  Text(
                    ball.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1A1A1A),
                      height: 1.3,
                    ),
                  ),
                if (ball.description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    ball.description,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isHighlighted
                          ? const Color(0xFF22252A)
                          : const Color(0xFF6B7077),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadSquads() async {
    if (_squadLoading || _squadRequested) return;
    setState(() {
      _squadLoading = true;
      _squadError = false;
      _squadRequested = true;
    });
    try {
      final api = ApiService();
      final primaryResults = await Future.wait<dynamic>([
        _tryLoadPlayerGroup(api.fetchPlayingXi(widget.matchId), 'Playing XI'),
        _tryLoadPlayerGroup(
          api.fetchBenchPlayers(widget.matchId),
          'bench players',
        ),
        _tryLoadPlayerGroup(
          api.fetchImpactPlayers(widget.matchId),
          'impact players',
        ),
      ]);

      final playingXi = primaryResults[0];
      final benchPlayers = primaryResults[1];
      final impactPlayers = primaryResults[2];
      final hasPrimaryData = [
        playingXi,
        benchPlayers,
        impactPlayers,
      ].any((data) => _playerMaps(data).isNotEmpty);

      dynamic fallbackData;
      if (!hasPrimaryData) {
        fallbackData = await api.fetchSquads(widget.matchId);
      }

      if (!mounted) return;
      setState(() {
        _playingXiData = playingXi;
        _benchPlayersData = benchPlayers;
        _impactPlayersData = impactPlayers;
        _squadData = fallbackData;
        _usingFallbackSquad = !hasPrimaryData;
        _squadLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _squadLoading = false;
        _squadError = true;
        _squadRequested = false;
      });
      debugPrint('Unable to load squads: $error');
    }
  }

  Future<dynamic> _tryLoadPlayerGroup(
    Future<dynamic> request,
    String groupName,
  ) async {
    try {
      return await request;
    } catch (error) {
      debugPrint('Unable to load $groupName: $error');
      return null;
    }
  }

  List<Map<String, dynamic>> _playerMaps(dynamic value) {
    if (value is List) {
      return value.expand(_playerMaps).toList();
    }
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final playerCollections = [
        'players',
        'playingXI',
        'playing_xi',
        'playing 11',
        'player_list',
        'players_list',
        'team_players',
        'squad',
        'squad_list',
        'player',
        'data',
      ];
      final nestedPlayers = <Map<String, dynamic>>[];
      for (final key in playerCollections) {
        final nested = map[key];
        if (nested is Map || nested is List) {
          nestedPlayers.addAll(_playerMaps(nested));
        }
      }
      if (nestedPlayers.isNotEmpty) return nestedPlayers;

      final playerName =
          [
                'player_name',
                'full_name',
                'fullName',
                'name',
                'short_name',
                'shortName',
                'title',
              ]
              .map((key) => map[key]?.toString().trim() ?? '')
              .firstWhere((name) => name.isNotEmpty, orElse: () => '');
      final hasPlayerDetails = const [
        'id',
        'player_id',
        'playerId',
        'pid',
        'player_role',
        'play_role',
        'playing_role',
        'role',
        'role_name',
        'type',
        'player_img',
        'player_image',
        'image_url',
      ].any(map.containsKey);
      if (playerName.isNotEmpty && hasPlayerDetails) {
        return [map];
      }
      return map.entries
          .where(
            (entry) => !const {
              'team_id',
              'teamId',
              'team_name',
              'teamName',
              'short',
              'short_name',
            }.contains(entry.key),
          )
          .map((entry) => entry.value)
          .expand(_playerMaps)
          .toList();
    }
    if (value is String) {
      final name = value.trim();
      return name.isEmpty
          ? const []
          : [
              {'name': name},
            ];
    }
    return const [];
  }

  String _normalizeSquadValue(dynamic value) =>
      value?.toString().trim().toLowerCase().replaceAll(
        RegExp(r'[^a-z0-9]'),
        '',
      ) ??
      '';

  List<String> _squadTeamAliases(String side) {
    final isTeamA = side == 'team_a';
    return [
      side,
      isTeamA ? 'team1' : 'team2',
      isTeamA ? 'team_1' : 'team_2',
      _text('${side}_id'),
      _text(side),
      _text('${side}_short'),
    ].map(_normalizeSquadValue).where((value) => value.isNotEmpty).toList();
  }

  bool _isSquadTeam(dynamic value, String side) {
    final candidate = _normalizeSquadValue(value);
    return candidate.isNotEmpty &&
        _squadTeamAliases(side)
            .any((alias) => candidate == alias || candidate.contains(alias));
  }

  List<Map<String, dynamic>> _teamPlayersFrom(dynamic value, String side) {
    if (value is List) {
      final teamMaps = value.whereType<Map>().toList();
      if (teamMaps.length >= 2 &&
          teamMaps.any(
            (team) => team.keys.any(
              (key) => const {
                'players',
                'playingxi',
                'playing_xi',
                'playing11',
                'squad',
              }.contains(key.toString().toLowerCase()),
            ),
          )) {
        final matchingTeams = teamMaps.where((team) {
          final labels = [
            team['team_id'],
            team['teamId'],
            team['id'],
            team['team_name'],
            team['teamName'],
            team['team'],
            team['name'],
            team['short'],
            team['short_name'],
          ];
          return labels.any((label) => _isSquadTeam(label, side));
        }).toList();
        final index = side == 'team_a' ? 0 : 1;
        final team = matchingTeams.isNotEmpty
            ? matchingTeams.first
            : teamMaps[index];
        return _playerMaps(team);
      }
      return const [];
    }
    if (value is! Map) return const [];

    final map = Map<String, dynamic>.from(value);
    final aliases = _squadTeamAliases(side);
    for (final entry in map.entries) {
      final key = _normalizeSquadValue(entry.key);
      if ((entry.value is Map || entry.value is List) &&
          aliases.any((alias) => key == alias || key.contains(alias))) {
        final players = _playerMaps(entry.value);
        if (players.isNotEmpty) return players;
      }
    }

    final teams = map['teams'] ?? map['team_list'] ?? map['teamList'];
    if (teams is List) {
      final players = _teamPlayersFrom(teams, side);
      if (players.isNotEmpty) return players;
    }

    final labels = [
      map['team_id'],
      map['id'],
      map['team_name'],
      map['team'],
      map['name'],
      map['short'],
      map['short_name'],
    ];
    if (labels.any((label) => _isSquadTeam(label, side))) {
      final players = _playerMaps(map);
      if (players.isNotEmpty) return players;
    }

    for (final nested in map.values) {
      final players = _teamPlayersFrom(nested, side);
      if (players.isNotEmpty) return players;
    }
    return const [];
  }

  List<Map<String, dynamic>> _playersFor(String side, [dynamic source]) {
    final data = source ?? _squadData;
    final teamPlayers = _teamPlayersFrom(data, side);
    if (teamPlayers.isNotEmpty) return teamPlayers;

    final aliases = _squadTeamAliases(side);
    final allPlayers = _playerMaps(data);
    final matchingPlayers = allPlayers.where((player) {
      final teamValues = [
        player['team_id'],
        player['teamId'],
        player['team_name'],
        player['teamName'],
        player['team'],
        player['team_short'],
      ].map(_normalizeSquadValue);
      return teamValues.any((value) => aliases.any((alias) => value == alias));
    }).toList();
    if (matchingPlayers.isNotEmpty) return matchingPlayers;

    // Some responses return one unlabelled player list in team order.
    if (allPlayers.length >= 2 &&
        allPlayers.every(
          (player) =>
              !player.containsKey('team_id') &&
              !player.containsKey('teamId') &&
              !player.containsKey('team_name') &&
              !player.containsKey('teamName'),
        )) {
      final split = (allPlayers.length / 2).ceil();
      return side == 'team_a'
          ? allPlayers.take(split).toList()
          : allPlayers.skip(split).toList();
    }
    return const [];
  }

  String get _date {
    final matchDate = _text('match_date');
    final matchTime = _text('match_time');
    final date = _parsedMatchDate();
    if (date == null) {
      return [
        matchDate,
        matchTime,
      ].where((value) => value.isNotEmpty).join(' - ');
    }

    final today = DateTime.now();
    final day = DateTime(date.year, date.month, date.day);
    final todayDate = DateTime(today.year, today.month, today.day);
    final dayOffset = day.difference(todayDate).inDays;
    final dateLabel = dayOffset == 0
        ? 'Today'
        : dayOffset == 1
        ? 'Tomorrow'
        : matchDate.isNotEmpty
        ? matchDate
        : '${date.day} ${_monthNames[date.month - 1]}';

    return [
      dateLabel,
      matchTime,
    ].where((value) => value.isNotEmpty).join(' - ');
  }

  static const _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  DateTime? _parsedMatchDate() {
    final fullDateTime = DateTime.tryParse(_text('date_time'));
    if (fullDateTime != null) return fullDateTime.toLocal();

    final rawDate = _text('match_date');
    final parsed = DateTime.tryParse(rawDate);
    if (parsed != null) return parsed;

    final parts = RegExp(r'^(\d{1,2})[-\s]+([A-Za-z]+)(?:[-\s]+(\d{4}))?$')
        .firstMatch(rawDate);
    if (parts == null) return null;

    final day = int.tryParse(parts.group(1)!);
    final monthName = parts.group(2)!.toLowerCase();
    final month =
        _monthNames.indexWhere(
          (name) =>
              name.toLowerCase() == monthName ||
              name.toLowerCase().startsWith(monthName),
        ) +
        1;
    if (day == null || month == 0 || day < 1 || day > 31) return null;

    final suppliedYear = int.tryParse(parts.group(3) ?? '');
    if (suppliedYear != null) return DateTime(suppliedYear, month, day);

    final now = DateTime.now();
    final candidates = [
      DateTime(now.year - 1, month, day),
      DateTime(now.year, month, day),
      DateTime(now.year + 1, month, day),
    ];
    candidates.sort(
      (a, b) => a
          .difference(now)
          .inDays
          .abs()
          .compareTo(b.difference(now).inDays.abs()),
    );
    return candidates.first;
  }

  Future<void> _share(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final text =
        '${_text('team_a')} vs ${_text('team_b')}\n\n'
        '${_text('series')}\n\n$_date\n\n${_text('venue')}';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: origin),
      );
    } catch (_) {
      if (buttonContext.mounted) {
        ScaffoldMessenger.of(buttonContext).showSnackBar(
          const SnackBar(content: Text('Unable to share match info.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _liveRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabCount = _isLive ? 7 : 6;
    final requestedIndex = widget.openLiveTab && _isLive
        ? 1
        : _isLive && widget.initialTab > 0
        ? widget.initialTab + 1
        : widget.initialTab;
    final initialIndex = requestedIndex.clamp(0, tabCount - 1);
    final teamA = _text('team_a');
    final teamB = _text('team_b');
    final headerTitle = _isLive && teamA.isNotEmpty && teamB.isNotEmpty
        ? '$teamA vs $teamB'
        : _text('series', 'Match info');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              headerTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: 2),
            if (_match != null)
              Text(
                '${_text('matchs')}, ${_text('place')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.secondary,
                ),
              ),
          ],
        ),
        actions: [
          Builder(
            builder: (buttonContext) => IconButton(
              tooltip: 'Share match',
              onPressed: _match == null ? null : () => _share(buttonContext),
              icon: const Icon(Icons.share_outlined),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.appPrimary),
            )
          : _match == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to load match info.'),
                  TextButton(onPressed: _fetch, child: const Text('Retry')),
                ],
              ),
            )
          : PageStorage(
              bucket: _tabStorageBucket,
              child: DefaultTabController(
                key: ValueKey('${widget.matchId}-$_isLive-$initialIndex'),
                length: tabCount,
                initialIndex: initialIndex,
                child: _SquadTabWatcher(
                  squadTabIndex: _squadTabIndex,
                  onSquadSelected: _loadSquads,
                  commentaryTabIndex: _commentaryTabIndex,
                  onCommentarySelected: _loadCommentary,
                  child: Column(
                    children: [
                      if (!_isLive) _teamHeader(),
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.screenHorizontal,
                          ),
                          indicatorPadding: EdgeInsets.zero,
                          labelColor: AppColors.primary,
                          unselectedLabelColor: AppColors.secondary,
                          indicatorColor: AppColors.appPrimary,
                          labelStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          tabs: [
                            const Tab(text: 'INFO'),
                            if (_isLive) const Tab(text: 'LIVE'),
                            const Tab(text: 'SQUAD'),
                            const Tab(text: 'COMMENTARY'),
                            const Tab(text: 'SCORE CARD'),
                            const Tab(text: 'POINTS TABLE'),
                            const Tab(text: 'ODDS HISTORY'),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _infoTable(),
                            if (_isLive) _liveTab(),
                            _squadTab(),
                            _commentaryTab(),
                            for (final name in [
                              'Score card',
                              'Points table',
                              'Odds history',
                            ])
                              Center(
                                child: Text(
                                  '$name is not available for this match.',
                                  style: const TextStyle(
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _squadTab() {
    if (_squadLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.appPrimary),
      );
    }
    if (_squadError) {
      return Center(
        child: TextButton(
          onPressed: _loadSquads,
          child: const Text('Unable to load squads. Tap to retry.'),
        ),
      );
    }
    if (!_squadRequested) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.appPrimary),
      );
    }

    final sections = _usingFallbackSquad
        ? [('Team Squad', _squadData)]
        : [
            ('Playing XI', _playingXiData),
            ('Bench', _benchPlayersData),
            ('Impact', _impactPlayersData),
          ];
    final availableSections = sections.where((section) {
      return _playersFor('team_a', section.$2).isNotEmpty ||
          _playersFor('team_b', section.$2).isNotEmpty;
    }).toList();
    if (availableSections.isEmpty) {
      return const Center(
        child: Text(
          'No squad information available.',
          style: TextStyle(color: AppColors.secondary),
        ),
      );
    }

    return Container(
      color: const Color(0xFFF7F7F7),
      child: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenEdges,
              vertical: 10,
            ),
            child: Row(
              children: [
                _squadTeamAvatar('team_a_img'),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _text('team_a_short', 'TEAM A'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(
                  child: Text(
                    _text('team_b_short', 'TEAM B'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 10),
                _squadTeamAvatar('team_b_img'),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final section in availableSections)
                  _playerSection(section.$1, section.$2),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _playerSection(String title, dynamic data) {
    final teamA = _playersFor('team_a', data);
    final teamB = _playersFor('team_b', data);
    if (teamA.isEmpty && teamB.isEmpty) return const SizedBox.shrink();

    final rowCount = teamA.length > teamB.length ? teamA.length : teamB.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5, bottom: 8),
          child: Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
        ),
        for (var index = 0; index < rowCount; index++)
          _squadRow(
            index < teamA.length ? teamA[index] : null,
            index < teamB.length ? teamB[index] : null,
          ),
      ],
    );
  }

  Widget _squadTeamAvatar(String imageKey) {
    final imageUrl = _text(imageKey);
    return CircleAvatar(
      radius: 17,
      backgroundColor: const Color(0xFFD6D6D6),
      backgroundImage: imageUrl.startsWith('http')
          ? NetworkImage(imageUrl)
          : null,
    );
  }

  Widget _squadRow(
    Map<String, dynamic>? playerA,
    Map<String, dynamic>? playerB,
  ) {
    return Container(
      height: 60,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(child: _playerCell(playerA, imageFirst: true)),
          const VerticalDivider(
            width: 1,
            thickness: 1,
            color: AppColors.border,
          ),
          Expanded(child: _playerCell(playerB, imageFirst: false)),
        ],
      ),
    );
  }

  Widget _playerCell(Map<String, dynamic>? player, {required bool imageFirst}) {
    if (player == null) return const SizedBox.expand();
    String value(List<String> keys) {
      for (final key in keys) {
        final text = player[key]?.toString().trim() ?? '';
        if (text.isNotEmpty) return text;
      }
      return '';
    }

    final name = value(const [
      'player_name',
      'player_full_name',
      'full_name',
      'fullName',
      'name',
      'short_name',
      'shortName',
      'title',
      'player',
    ]);
    final role = value(const [
      'player_role',
      'play_role',
      'playing_role',
      'playingRole',
      'role',
      'role_name',
      'type',
    ]);
    final imageUrl = value(const [
      'player_img',
      'player_image',
      'player_image_url',
      'playerImage',
      'image_url',
      'imageUrl',
      'image',
      'img',
      'photo',
      'faceimageid',
      'imageId',
    ]);
    final avatar = CircleAvatar(
      radius: 15,
      backgroundColor: const Color(0xFFD6D6D6),
      backgroundImage: imageUrl.startsWith('http')
          ? NetworkImage(imageUrl)
          : null,
      child: imageUrl.isEmpty ? const SizedBox.shrink() : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenEdges),
      child: Row(
        children: imageFirst
            ? [
                avatar,
                const SizedBox(width: 10),
                Expanded(child: _playerLabels(name, role)),
              ]
            : [
                Expanded(child: _playerLabels(name, role, alignRight: true)),
                const SizedBox(width: 10),
                avatar,
              ],
      ),
    );
  }

  Widget _playerLabels(String name, String role, {bool alignRight = false}) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: alignRight
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          name.isEmpty ? '—' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
        if (role.isNotEmpty)
          Text(
            role,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontStyle: FontStyle.italic,
              color: AppColors.secondary,
            ),
          ),
      ],
    );
  }

  Widget _teamHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        20,
        AppSpacing.screenHorizontal,
        0,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _team('team_a', 'team_a_img', imageFirst: true)),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.bolt, color: Color(0xFFb49a68), size: 26),
              ),
              Expanded(child: _team('team_b', 'team_b_img', imageFirst: false)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.appPrimary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
            child: Text(
              _date,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.appPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _team(String nameKey, String imageKey, {required bool imageFirst}) {
    final url = _text(imageKey);
    final image = Container(
      width: 56,
      height: 56,
      padding: const EdgeInsets.all(1),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.border,
      ),
      child: ClipOval(
        child: ColoredBox(
          color: Colors.white,
          child: url.isEmpty
              ? const Center(child: Icon(Icons.sports_cricket))
              : Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Center(child: Icon(Icons.sports_cricket)),
                ),
        ),
      ),
    );
    final name = Flexible(
      child: Text(
        _text(nameKey),
        textAlign: imageFirst ? TextAlign.left : TextAlign.right,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
    return Row(
      mainAxisAlignment: imageFirst
          ? MainAxisAlignment.start
          : MainAxisAlignment.end,
      children: imageFirst
          ? [image, const SizedBox(width: 8), name]
          : [name, const SizedBox(width: 8), image],
    );
  }

  Widget _infoTable() {
    final rows = <(String, String)>[
      ('Match', _text('matchs')),
      ('Match Type', _text('match_type')),
      ('Date', _date),
    ];
    final toss = _tossTableValue();
    if (toss.isNotEmpty) rows.add(('Toss', toss));
    rows
      ..add(('Series', _text('series')))
      ..add(('Venue', _text('venue')));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              for (int i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(
                          rows[i].$1,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          rows[i].$2.isEmpty ? '—' : rows[i].$2,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Venue Guide',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 220,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_venueImage.isNotEmpty)
                  Image.network(
                    _venueImage,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const ColoredBox(color: Color(0xFFD6D6D6)),
                  )
                else
                  const ColoredBox(color: Color(0xFFD6D6D6)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Colors.black54, Colors.transparent],
                      stops: [0, 0.6],
                    ),
                  ),
                ),
                if (_venueLoading)
                  const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.appPrimary,
                    ),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        [
                          _text('venue'),
                          _text('place'),
                        ].where((value) => value.isNotEmpty).join(', '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SquadTabWatcher extends StatefulWidget {
  final int squadTabIndex;
  final VoidCallback onSquadSelected;
  final int? commentaryTabIndex;
  final VoidCallback? onCommentarySelected;
  final Widget child;

  const _SquadTabWatcher({
    required this.squadTabIndex,
    required this.onSquadSelected,
    this.commentaryTabIndex,
    this.onCommentarySelected,
    required this.child,
  });

  @override
  State<_SquadTabWatcher> createState() => _SquadTabWatcherState();
}

class _SquadTabWatcherState extends State<_SquadTabWatcher> {
  TabController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.of(context);
    if (identical(controller, _controller)) return;
    _controller?.removeListener(_handleTabChanged);
    _controller = controller;
    controller.addListener(_handleTabChanged);
    _handleTabChanged();
  }

  @override
  void didUpdateWidget(covariant _SquadTabWatcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.squadTabIndex != widget.squadTabIndex ||
        oldWidget.commentaryTabIndex != widget.commentaryTabIndex) {
      _handleTabChanged();
    }
  }

  void _handleTabChanged() {
    final index = _controller?.index;
    if (index == widget.squadTabIndex) {
      widget.onSquadSelected();
    }
    if (widget.commentaryTabIndex != null &&
        index == widget.commentaryTabIndex) {
      widget.onCommentarySelected?.call();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_handleTabChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _SessionHistoryRow {
  final String over;
  final String sessionRange;
  final String score;
  final bool? passed;
  final String oddsText;

  const _SessionHistoryRow({
    required this.over,
    required this.sessionRange,
    required this.score,
    required this.passed,
    required this.oddsText,
  });
}

class _TeamDrs {
  final String shortName;
  final String imageUrl;
  final String left;
  final String pass;
  final String fail;

  const _TeamDrs({
    required this.shortName,
    required this.imageUrl,
    required this.left,
    required this.pass,
    required this.fail,
  });
}

class _OversScrollBehavior extends MaterialScrollBehavior {
  const _OversScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}

class _OverSummary {
  final int overNumber;
  final List<String> balls;
  final int runs;
  final int legalCount;
  final bool isCurrent;

  const _OverSummary({
    required this.overNumber,
    required this.balls,
    required this.runs,
    required this.legalCount,
    required this.isCurrent,
  });
}

class _LiveBannerIndicator extends StatefulWidget {
  const _LiveBannerIndicator();

  @override
  State<_LiveBannerIndicator> createState() => _LiveBannerIndicatorState();
}

class _LiveBannerIndicatorState extends State<_LiveBannerIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);

  late final Animation<double> _opacity = Tween<double>(
    begin: 0.35,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: _opacity,
          child: const Icon(
            Icons.sensors,
            color: Color(0xFFE53935),
            size: 12,
          ),
        ),
        const SizedBox(width: 4),
        const Text(
          'LIVE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _RotatingBallIcon extends StatefulWidget {
  final double size;

  const _RotatingBallIcon({this.size = 40});

  @override
  State<_RotatingBallIcon> createState() => _RotatingBallIconState();
}

class _RotatingBallIconState extends State<_RotatingBallIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: SvgPicture.asset(
        'assets/icons/ball.svg',
        width: widget.size,
        height: widget.size,
      ),
    );
  }
}

class _ConfettiOverlay extends StatefulWidget {
  const _ConfettiOverlay({super.key});

  @override
  State<_ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<_ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  static const List<Color> _palette = [
    Color(0xFFFFEE6A),
    Color(0xFF42A5F5),
    Color(0xFF26C6DA),
    Color(0xFF66BB6A),
    Color(0xFFFFA726),
    Color(0xFFEC407A),
    Color(0xFFFFFFFF),
  ];

  late final List<_ConfettiParticle> _particles = _generateParticles();
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  List<_ConfettiParticle> _generateParticles() {
    final random = math.Random(4);
    return List.generate(38, (index) {
      final fromLeft = index.isEven;
      final angle = fromLeft
          ? -math.pi * 0.42 + random.nextDouble() * math.pi * 0.32
          : -math.pi * 0.58 - random.nextDouble() * math.pi * 0.32;
      final speed = 0.42 + random.nextDouble() * 0.55;
      return _ConfettiParticle(
        startX: fromLeft
            ? 0.04 + random.nextDouble() * 0.18
            : 0.78 + random.nextDouble() * 0.18,
        startY: 0.18 + random.nextDouble() * 0.25,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        gravity: 0.95 + random.nextDouble() * 0.45,
        size: 4.5 + random.nextDouble() * 4.5,
        rotationSpeed: (random.nextDouble() - 0.5) * 10,
        phase: random.nextDouble() * 0.35,
        isCircle: index % 4 == 0,
        color: _palette[index % _palette.length],
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: _ConfettiPainter(
            particles: _particles,
            progress: _controller.value,
          ),
        );
      },
    );
  }
}

class _ConfettiParticle {
  final double startX;
  final double startY;
  final double vx;
  final double vy;
  final double gravity;
  final double size;
  final double rotationSpeed;
  final double phase;
  final bool isCircle;
  final Color color;

  const _ConfettiParticle({
    required this.startX,
    required this.startY,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.size,
    required this.rotationSpeed,
    required this.phase,
    required this.isCircle,
    required this.color,
  });
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;
  final double progress;

  _ConfettiPainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final t = ((progress - p.phase) / (1 - p.phase)).clamp(0.0, 1.0);
      if (t <= 0) continue;

      final x = (p.startX + p.vx * t * 0.72) * size.width;
      final y =
          (p.startY + p.vy * t * 0.65 + 0.5 * p.gravity * t * t) * size.height;
      final opacity = t < 0.7 ? 1.0 : ((1 - t) / 0.3).clamp(0.0, 1.0);
      if (opacity <= 0.01) continue;

      final paint = Paint()..color = p.color.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotationSpeed * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.55,
            ),
            const Radius.circular(1),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _TossNotchBanner extends StatelessWidget {
  final String text;

  const _TossNotchBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TossNotchPainter(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 210),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 4, 26, 6),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF222222),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _TossNotchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const shoulder = 18.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..cubicTo(w - shoulder * 0.45, 0, w - shoulder * 0.55, h, w - shoulder, h)
      ..lineTo(shoulder, h)
      ..cubicTo(shoulder * 0.55, h, shoulder * 0.45, 0, 0, 0)
      ..close();

    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MatchMomentumChart extends StatelessWidget {
  final List<double> points;

  const _MatchMomentumChart({required this.points});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(
            width: 30,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '100%',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: Color(0xFF6B7077),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '50%',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: Color(0xFF6B7077),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: CustomPaint(
              painter: _MatchMomentumPainter(points),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchMomentumPainter extends CustomPainter {
  final List<double> rawPoints;

  _MatchMomentumPainter(this.rawPoints);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const topPad = 4.0;
    const bottomPad = 2.0;
    final chartH = h - topPad - bottomPad;

    // Subtle horizontal grid lines at 100%, 50%, 0%
    final gridPaint = Paint()
      ..color = const Color(0xFFEBECEE)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, topPad), Offset(w, topPad), gridPaint);
    canvas.drawLine(
      Offset(0, topPad + chartH * 0.5),
      Offset(w, topPad + chartH * 0.5),
      gridPaint,
    );
    canvas.drawLine(
      Offset(0, topPad + chartH),
      Offset(w, topPad + chartH),
      gridPaint,
    );

    // Normalize data points into [0.05..0.95] so the line stays cleanly inside
    final List<double> normalized;
    if (rawPoints.length >= 2) {
      final minVal = rawPoints.reduce((a, b) => a < b ? a : b);
      final maxVal = rawPoints.reduce((a, b) => a > b ? a : b);
      final span = (maxVal - minVal).abs();
      normalized = rawPoints.map((v) {
        if (span < 0.001) return 0.65;
        return 0.15 + ((v - minVal) / span) * 0.78;
      }).toList();
    } else if (rawPoints.length == 1) {
      normalized = const [0.65, 0.65];
    } else {
      // No momentum history yet — render flat midline baseline.
      final midY = topPad + chartH * 0.5;
      final dashPaint = Paint()
        ..color = const Color(0xFFD0D5DD)
        ..strokeWidth = 1.5;
      for (double x = 0; x < w; x += 8) {
        canvas.drawLine(
          Offset(x, midY),
          Offset((x + 4).clamp(0, w), midY),
          dashPaint,
        );
      }
      return;
    }

    final pts = <Offset>[];
    for (var i = 0; i < normalized.length; i++) {
      final x = (i / (normalized.length - 1)) * w;
      final y = topPad + (1 - normalized[i]) * chartH;
      pts.add(Offset(x, y));
    }

    final splitIndex = (pts.length - 1) ~/ 2;
    final splitPoint = pts[splitIndex];

    // Vertical dashed divider at transition point
    final dashedPaint = Paint()
      ..color = const Color(0xFFD5D9E0)
      ..strokeWidth = 1;
    for (double y = topPad; y < topPad + chartH; y += 5) {
      canvas.drawLine(
        Offset(splitPoint.dx, y),
        Offset(splitPoint.dx, (y + 3).clamp(topPad, topPad + chartH)),
        dashedPaint,
      );
    }

    _drawSmoothSegment(
      canvas,
      pts.sublist(0, splitIndex + 1),
      topPad + chartH,
      const Color(0xFF0B63E5),
    );
    _drawSmoothSegment(
      canvas,
      pts.sublist(splitIndex),
      topPad + chartH,
      const Color(0xFF0FA958),
    );

    // Transition marker dot (blue with crisp white ring)
    canvas.drawCircle(splitPoint, 5, Paint()..color = Colors.white);
    canvas.drawCircle(
      splitPoint,
      3.5,
      Paint()..color = const Color(0xFF0B63E5),
    );
  }

  void _drawSmoothSegment(
    Canvas canvas,
    List<Offset> segment,
    double baseY,
    Color color,
  ) {
    if (segment.length < 2) return;
    final linePath = Path()..moveTo(segment.first.dx, segment.first.dy);
    for (var i = 0; i < segment.length - 1; i++) {
      final p0 = segment[i];
      final p1 = segment[i + 1];
      final midX = (p0.dx + p1.dx) * 0.5;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(segment.last.dx, baseY)
      ..lineTo(segment.first.dx, baseY)
      ..close();

    final fillRect = Rect.fromLTRB(
      segment.first.dx,
      0,
      segment.last.dx,
      baseY,
    );
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.28),
          color.withValues(alpha: 0.04),
        ],
      ).createShader(fillRect);
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _MatchMomentumPainter oldDelegate) {
    if (oldDelegate.rawPoints.length != rawPoints.length) return true;
    for (var i = 0; i < rawPoints.length; i++) {
      if (oldDelegate.rawPoints[i] != rawPoints[i]) return true;
    }
    return false;
  }
}

class _CommentaryBall {
  final int commentaryId;
  final int type;
  final String overs;
  final String wicket;
  final String wides;
  final String byes;
  final String legbyes;
  final String noballs;
  final String runs;
  final String title;
  final String description;

  const _CommentaryBall({
    required this.commentaryId,
    required this.type,
    required this.overs,
    required this.wicket,
    required this.wides,
    required this.byes,
    required this.legbyes,
    required this.noballs,
    required this.runs,
    required this.title,
    required this.description,
  });

  factory _CommentaryBall.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : const <String, dynamic>{};

    String str(dynamic value) => value?.toString().trim() ?? '';

    return _CommentaryBall(
      commentaryId: int.tryParse(str(json['commentary_id'])) ?? 0,
      type: int.tryParse(str(json['type'])) ?? 1,
      overs: str(data['overs']),
      wicket: str(data['wicket']),
      wides: str(data['wides']),
      byes: str(data['byes']),
      legbyes: str(data['legbyes']),
      noballs: str(data['noballs']),
      runs: str(data['runs']),
      title: str(data['title']),
      description: str(data['description']),
    );
  }

  bool get isWicket => wicket.isNotEmpty && wicket != '0';

  bool get isLegal {
    final upper = runs.toUpperCase();
    return !upper.contains('WD') && !upper.contains('NB');
  }

  String get badgeLabel {
    if (isWicket) return 'W';
    if (runs.isEmpty || runs == '0') return '•';
    return runs;
  }

  double get sortValue {
    final parsed = double.tryParse(overs);
    if (parsed != null) return parsed;
    return commentaryId.toDouble();
  }

  int get totalRuns {
    final token = runs.trim().toUpperCase();
    final direct = int.tryParse(token);
    if (direct != null) {
      return isWicket ? 0 : direct;
    }

    final digitsMatch = RegExp(r'\d+').firstMatch(token);
    final digits = digitsMatch == null
        ? 0
        : (int.tryParse(digitsMatch.group(0)!) ?? 0);

    if (token.contains('WD')) {
      final extra = int.tryParse(wides) ?? 0;
      if (digits > 0) return digits;
      return extra > 0 ? extra : 1;
    }
    if (token.contains('NB')) {
      final extra = int.tryParse(noballs) ?? 0;
      if (digits > 0) return digits + 1;
      return extra > 0 ? extra : 1;
    }
    if (token.contains('LB')) {
      final extra = int.tryParse(legbyes) ?? 0;
      if (extra > 0) return extra;
      if (digits > 0) return digits;
      final descUpper = description.toUpperCase();
      if (descUpper.startsWith('FOUR')) return 4;
      if (descUpper.startsWith('SIX')) return 6;
      return 0;
    }
    if (token == 'B' || token.endsWith('B')) {
      final extra = int.tryParse(byes) ?? 0;
      if (extra > 0) return extra;
      if (digits > 0) return digits;
      final descUpper = description.toUpperCase();
      if (descUpper.startsWith('FOUR')) return 4;
      if (descUpper.startsWith('SIX')) return 6;
      return 0;
    }
    return digits;
  }
}

class _CommentaryOver {
  final int overNumber;
  final List<_CommentaryBall> balls;

  const _CommentaryOver({
    required this.overNumber,
    required this.balls,
  });

  List<_CommentaryBall> get chronologicalBalls => balls.reversed.toList();

  int get totalRuns => balls.fold<int>(0, (sum, ball) => sum + ball.totalRuns);

  bool get isComplete => balls.where((ball) => ball.isLegal).length >= 6;
}
