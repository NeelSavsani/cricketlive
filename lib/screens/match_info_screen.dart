import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class MatchInfoScreen extends StatefulWidget {
  final String matchId;
  final int initialTab;
  final bool isLiveMatch;

  const MatchInfoScreen({
    super.key,
    required this.matchId,
    this.initialTab = 0,
    this.isLiveMatch = false,
  });

  @override
  State<MatchInfoScreen> createState() => _MatchInfoScreenState();
}

class _MatchInfoScreenState extends State<MatchInfoScreen> {
  Map<String, dynamic>? _match;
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
  bool _loading = true;
  bool _fetching = false;
  final PageStorageBucket _tabStorageBucket = PageStorageBucket();

  @override
  void initState() {
    super.initState();
    _fetch();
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

  bool get _isLive {
    final status = _text('match_status').toLowerCase();
    return widget.isLiveMatch ||
        status.contains('live') ||
        status.contains('in progress') ||
        status.contains('stumps');
  }

  int get _squadTabIndex => _isLive ? 2 : 1;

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
  Widget build(BuildContext context) {
    final tabCount = _isLive ? 7 : 6;
    final requestedIndex = _isLive && widget.initialTab > 0
        ? widget.initialTab + 1
        : widget.initialTab;
    final initialIndex = requestedIndex.clamp(0, tabCount - 1);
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
              _text('series', 'Match info'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            SizedBox(height: 2,),
            if (_match != null)
              Text(
                '${_text('matchs')} match, ${_text('place')}',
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
                  child: Column(
                    children: [
                      _teamHeader(),
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenHorizontal-8),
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
                            if (_isLive)
                              const Center(
                                child: Text('Live match information'),
                              ),
                            _squadTab(),
                            for (final name in [
                              'Commentary',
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
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
      padding: const EdgeInsets.symmetric(horizontal: 10),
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
  final Widget child;

  const _SquadTabWatcher({
    required this.squadTabIndex,
    required this.onSquadSelected,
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
    if (oldWidget.squadTabIndex != widget.squadTabIndex) {
      _handleTabChanged();
    }
  }

  void _handleTabChanged() {
    if (_controller?.index == widget.squadTabIndex) {
      widget.onSquadSelected();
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
