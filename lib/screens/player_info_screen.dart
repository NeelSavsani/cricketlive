import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html;

import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class PlayerInfoScreen extends StatefulWidget {
  final String playerId;
  final String initialName;
  final String initialRole;
  final String initialImage;

  const PlayerInfoScreen({
    super.key,
    required this.playerId,
    this.initialName = '',
    this.initialRole = '',
    this.initialImage = '',
  });

  @override
  State<PlayerInfoScreen> createState() => _PlayerInfoScreenState();
}

class _PlayerInfoScreenState extends State<PlayerInfoScreen> {
  final ApiService _api = ApiService();

  Map<String, dynamic> _player = const {};
  List<Map<String, dynamic>> _battingCareer = const [];
  List<Map<String, dynamic>> _bowlingCareer = const [];
  List<String> _teams = const [];
  List<String> _bioParagraphs = const [];

  bool _loading = true;
  bool _hasError = false;
  String _errorMessage = '';

  int _selectedBattingFormat = 0;
  int _selectedBowlingFormat = 0;

  @override
  void initState() {
    super.initState();
    _loadPlayerInfo();
  }

  Future<void> _loadPlayerInfo() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _hasError = false;
        _errorMessage = '';
      });
    }
    try {
      final data = await _api.fetchPlayerInfo(widget.playerId);
      final rawPlayer = data['player'];
      final playerMap = rawPlayer is Map
          ? Map<String, dynamic>.from(rawPlayer)
          : <String, dynamic>{};

      final batting = _parseCareerList(data['batting_career']);
      final bowling = _parseCareerList(data['bowling_career']);
      final teams = _parseTeams(data['teams']);
      final bio = _parseBioParagraphs(playerMap['description']?.toString() ?? '');

      if (!mounted) return;
      setState(() {
        _player = playerMap;
        _battingCareer = batting;
        _bowlingCareer = bowling;
        _teams = teams;
        _bioParagraphs = bio;
        _selectedBattingFormat = 0;
        _selectedBowlingFormat = 0;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _hasError = true;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  List<Map<String, dynamic>> _parseCareerList(dynamic raw) {
    if (raw is! List) return const [];
    final items = <Map<String, dynamic>>[];
    for (final entry in raw) {
      if (entry is Map) {
        items.add(Map<String, dynamic>.from(entry));
      }
    }
    return items;
  }

  List<String> _parseTeams(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final text = raw?.toString() ?? '';
    if (text.trim().isEmpty) return const [];
    return text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  List<String> _parseBioParagraphs(String rawHtml) {
    final trimmed = rawHtml.trim();
    if (trimmed.isEmpty) return const [];
    final fragment = html.parseFragment(trimmed);
    for (final el in fragment.querySelectorAll('script, style')) {
      el.remove();
    }
    final blocks = fragment.querySelectorAll('p, li, h1, h2, h3, h4');
    final results = <String>[];
    if (blocks.isNotEmpty) {
      for (final block in blocks) {
        final text = block.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (text.isNotEmpty) results.add(text);
      }
    } else {
      final plain = (fragment.text ?? '').replaceAll(RegExp(r'\r\n|\r'), '\n');
      for (final line in plain.split('\n')) {
        final cleaned = line.trim();
        if (cleaned.isNotEmpty) results.add(cleaned);
      }
    }
    return results;
  }

  String _field(String key, [String fallback = '']) {
    final value = _player[key]?.toString().trim() ?? '';
    return value.isNotEmpty ? value : fallback;
  }

  String _statValue(Map<String, dynamic> row, String key) {
    final value = row[key];
    if (value == null) return '-';
    final text = value.toString().trim();
    return text.isEmpty ? '-' : text;
  }

  int? _calculateAge(String rawBorn) {
    final cleaned = rawBorn.trim();
    if (cleaned.isEmpty) return null;

    DateTime? dob = DateTime.tryParse(cleaned);
    if (dob == null) {
      // Handle formats like "Dec 29, 1993" or "December 29, 1993"
      final match = RegExp(
        r'^([A-Za-z]+)\s+(\d{1,2}),?\s+(\d{4})$',
      ).firstMatch(cleaned);
      if (match != null) {
        final month = _monthIndex(match.group(1)!);
        final day = int.tryParse(match.group(2)!);
        final year = int.tryParse(match.group(3)!);
        if (month != null && day != null && year != null) {
          dob = DateTime(year, month, day);
        }
      }
    }
    if (dob == null) {
      // Handle formats like "29 Dec 1993"
      final match = RegExp(
        r'^(\d{1,2})\s+([A-Za-z]+),?\s+(\d{4})$',
      ).firstMatch(cleaned);
      if (match != null) {
        final day = int.tryParse(match.group(1)!);
        final month = _monthIndex(match.group(2)!);
        final year = int.tryParse(match.group(3)!);
        if (month != null && day != null && year != null) {
          dob = DateTime(year, month, day);
        }
      }
    }
    if (dob == null) return null;

    final now = DateTime.now();
    var age = now.year - dob.year;
    final hasHadBirthday =
        now.month > dob.month || (now.month == dob.month && now.day >= dob.day);
    if (!hasHadBirthday) age -= 1;
    return age >= 0 ? age : null;
  }

  int? _monthIndex(String name) {
    switch (name.toLowerCase().substring(0, name.length >= 3 ? 3 : name.length)) {
      case 'jan':
        return 1;
      case 'feb':
        return 2;
      case 'mar':
        return 3;
      case 'apr':
        return 4;
      case 'may':
        return 5;
      case 'jun':
        return 6;
      case 'jul':
        return 7;
      case 'aug':
        return 8;
      case 'sep':
        return 9;
      case 'oct':
        return 10;
      case 'nov':
        return 11;
      case 'dec':
        return 12;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _field('name', widget.initialName);
    final role = _field('play_role', widget.initialRole);
    final imageUrl = _field('image', widget.initialImage);
    final birthPlace = _field('birth_place');
    final born = _field('born');
    final age = _calculateAge(born);
    final metaParts = <String>[
      if (birthPlace.isNotEmpty) birthPlace,
      if (age != null) '$age yrs',
    ];
    final metaLine = metaParts.join(' \u2022 ');

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleSpacing: -10,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: AppColors.primary,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text(
            'PLAYER PROFILE',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.secondary,
              letterSpacing: 0.4,
            ),
          ),
        ),
        body: Column(
          children: [
            _PlayerHeroHeader(
              name: name,
              role: role,
              metaLine: metaLine,
              imageUrl: imageUrl,
            ),
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFEDEDED), width: 1),
                  bottom: BorderSide(color: Color(0xFFEDEDED), width: 1),
                ),
              ),
              child: const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                labelPadding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontal,
                ),
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.secondary,
                labelStyle: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
                unselectedLabelStyle: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
                indicatorColor: AppColors.appPrimary,
                indicatorWeight: 2.5,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                tabs: [
                  Tab(text: 'OVERVIEW', height: 42),
                  Tab(text: 'STATS', height: 42),
                  Tab(text: 'INFO', height: 42),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.appPrimary,
                      ),
                    )
                  : _hasError
                  ? _ErrorState(
                      message: _errorMessage,
                      onRetry: _loadPlayerInfo,
                    )
                  : TabBarView(
                      children: [
                        _buildOverviewTab(),
                        _buildStatsTab(),
                        _buildInfoTab(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    if (_battingCareer.isEmpty && _bowlingCareer.isEmpty) {
      return const _EmptyState(message: 'No career overview available.');
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
        AppSpacing.screenHorizontal,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_battingCareer.isNotEmpty) ...[
            _buildCareerSection(
              title: 'BATTING CAREER',
              records: _battingCareer,
              selectedIndex: _selectedBattingFormat,
              onSelectFormat: (index) {
                setState(() => _selectedBattingFormat = index);
              },
              rowsBuilder: (row) => [
                [
                  _StatCellData('Matches', _statValue(row, 'matches')),
                  _StatCellData('Inns', _statValue(row, 'inning')),
                  _StatCellData('Runs', _statValue(row, 'runs')),
                  _StatCellData('HS', _statValue(row, 'high_score')),
                ],
                [
                  _StatCellData('Avg', _statValue(row, 'avg')),
                  _StatCellData('SR', _statValue(row, 'sr')),
                  _StatCellData('100s', _statValue(row, 'hundreds')),
                  _StatCellData('50s', _statValue(row, 'fifty')),
                ],
                [
                  _StatCellData('4s', _statValue(row, 'fours')),
                  _StatCellData('6s', _statValue(row, 'sixes')),
                ],
              ],
            ),
          ],
          if (_battingCareer.isNotEmpty && _bowlingCareer.isNotEmpty)
            const SizedBox(height: AppSpacing.xxl),
          if (_bowlingCareer.isNotEmpty) ...[
            _buildCareerSection(
              title: 'BOWLING CAREER',
              records: _bowlingCareer,
              selectedIndex: _selectedBowlingFormat,
              onSelectFormat: (index) {
                setState(() => _selectedBowlingFormat = index);
              },
              rowsBuilder: (row) => [
                [
                  _StatCellData('Matches', _statValue(row, 'matches')),
                  _StatCellData('Inns', _statValue(row, 'inning')),
                  _StatCellData('Wkts', _statValue(row, 'wkts')),
                  _StatCellData('BBI', _statValue(row, 'bbi')),
                ],
                [
                  _StatCellData('Avg', _statValue(row, 'avg')),
                  _StatCellData('Econ', _statValue(row, 'economy')),
                  _StatCellData('SR', _statValue(row, 'sr')),
                  _StatCellData('5W', _statValue(row, 'five_wkt')),
                ],
                [
                  _StatCellData('4W', _statValue(row, 'four_wkt')),
                  _StatCellData('10W', _statValue(row, 'ten_wkt')),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatsTab() {
    if (_battingCareer.isEmpty && _bowlingCareer.isEmpty) {
      return const _EmptyState(message: 'No career statistics available.');
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
        AppSpacing.screenHorizontal,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_battingCareer.isNotEmpty) ...[
            _buildCareerSection(
              title: 'BATTING CAREER',
              records: _battingCareer,
              selectedIndex: _selectedBattingFormat,
              onSelectFormat: (index) {
                setState(() => _selectedBattingFormat = index);
              },
              rowsBuilder: (row) => [
                [
                  _StatCellData('Matches', _statValue(row, 'matches')),
                  _StatCellData('Inns', _statValue(row, 'inning')),
                  _StatCellData('Runs', _statValue(row, 'runs')),
                  _StatCellData('HS', _statValue(row, 'high_score')),
                ],
                [
                  _StatCellData('Avg', _statValue(row, 'avg')),
                  _StatCellData('SR', _statValue(row, 'sr')),
                  _StatCellData('100s', _statValue(row, 'hundreds')),
                  _StatCellData('50s', _statValue(row, 'fifty')),
                ],
                [
                  _StatCellData('4s', _statValue(row, 'fours')),
                  _StatCellData('6s', _statValue(row, 'sixes')),
                ],
                [
                  _StatCellData('Balls', _statValue(row, 'balls')),
                  _StatCellData('NO', _statValue(row, 'not_out')),
                  _StatCellData('Ducks', _statValue(row, 'ducks')),
                  _StatCellData('200s', _statValue(row, 'two_hundreds')),
                ],
              ],
            ),
          ],
          if (_battingCareer.isNotEmpty && _bowlingCareer.isNotEmpty)
            const SizedBox(height: AppSpacing.xxl),
          if (_bowlingCareer.isNotEmpty) ...[
            _buildCareerSection(
              title: 'BOWLING CAREER',
              records: _bowlingCareer,
              selectedIndex: _selectedBowlingFormat,
              onSelectFormat: (index) {
                setState(() => _selectedBowlingFormat = index);
              },
              rowsBuilder: (row) => [
                [
                  _StatCellData('Matches', _statValue(row, 'matches')),
                  _StatCellData('Inns', _statValue(row, 'inning')),
                  _StatCellData('Wkts', _statValue(row, 'wkts')),
                  _StatCellData('BBI', _statValue(row, 'bbi')),
                ],
                [
                  _StatCellData('Avg', _statValue(row, 'avg')),
                  _StatCellData('Econ', _statValue(row, 'economy')),
                  _StatCellData('SR', _statValue(row, 'sr')),
                  _StatCellData('5W', _statValue(row, 'five_wkt')),
                ],
                [
                  _StatCellData('Runs', _statValue(row, 'runs')),
                  _StatCellData('Balls', _statValue(row, 'balls')),
                  _StatCellData('4W', _statValue(row, 'four_wkt')),
                  _StatCellData('10W', _statValue(row, 'ten_wkt')),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCareerSection({
    required String title,
    required List<Map<String, dynamic>> records,
    required int selectedIndex,
    required ValueChanged<int> onSelectFormat,
    required List<List<_StatCellData>> Function(Map<String, dynamic> row)
    rowsBuilder,
  }) {
    final safeIndex = selectedIndex.clamp(0, records.length - 1);
    final activeRecord = records[safeIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.primary,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < records.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                _FormatChip(
                  label: (records[i]['match_type'] ?? '')
                      .toString()
                      .trim()
                      .toUpperCase(),
                  selected: i == safeIndex,
                  onTap: () => onSelectFormat(i),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md + 2),
        _CareerStatGridCard(rows: rowsBuilder(activeRecord)),
      ],
    );
  }

  Widget _buildInfoTab() {
    final infoRows = <MapEntry<String, String>>[
      if (_field('born').isNotEmpty) MapEntry('Born', _field('born')),
      if (_field('birth_place').isNotEmpty)
        MapEntry('Birth Place', _field('birth_place')),
      if (_field('height').isNotEmpty) MapEntry('Height', _field('height')),
      if (_field('style_bating').isNotEmpty)
        MapEntry('Batting Style', _field('style_bating')),
      if (_field('style_bowling').isNotEmpty)
        MapEntry('Bowling Style', _field('style_bowling')),
    ];

    if (infoRows.isEmpty && _bioParagraphs.isEmpty && _teams.isEmpty) {
      return const _EmptyState(message: 'No player information available.');
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
        AppSpacing.screenHorizontal,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (infoRows.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
                border: Border.all(color: const Color(0xFFECECEC)),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < infoRows.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF0F0F0),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.md + 2,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              infoRows[i].key,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppColors.secondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            flex: 3,
                            child: Text(
                              infoRows[i].value,
                              style: const TextStyle(
                                fontSize: 14,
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
          if (_bioParagraphs.isNotEmpty) ...[
            if (infoRows.isNotEmpty) const SizedBox(height: AppSpacing.xl),
            for (var i = 0; i < _bioParagraphs.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.lg),
              Text(
                _bioParagraphs[i],
                textAlign: TextAlign.justify,
                style: AppTypography.body
              ),
            ],
          ],
          if (_teams.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxl),
            const Text(
              'TEAM PLAYED FOR',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.primary,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < _teams.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFEEEEEE),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md + 2),
                child: Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: AppColors.appPrimary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.appPrimary.withValues(alpha: 0.35),
                            blurRadius: 6,
                            spreadRadius: 1,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        _teams[i],
                        style: const TextStyle(
                          fontSize: 14.5,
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
        ],
      ),
    );
  }
}

class _PlayerHeroHeader extends StatelessWidget {
  final String name;
  final String role;
  final String metaLine;
  final String imageUrl;

  const _PlayerHeroHeader({
    required this.name,
    required this.role,
    required this.metaLine,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.xs,
                bottom: AppSpacing.md + 2,
                right: AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name.isEmpty ? 'Player Profile' : name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                      height: 1.5,
                    ),
                  ),
                  if (role.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                  if (metaLine.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm + 2),
                    Text(
                      metaLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(
            width: 112,
            height: 108,
            child: imageUrl.startsWith('http')
                ? Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    cacheWidth: 336,
                    cacheHeight: 324,
                    errorBuilder: (context, error, stackTrace) =>
                        const _PlayerImageFallback(),
                  )
                : const _PlayerImageFallback(),
          ),
        ],
      ),
    );
  }
}

class _PlayerImageFallback extends StatelessWidget {
  const _PlayerImageFallback();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: 82,
        height: 82,
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        decoration: const BoxDecoration(
          color: Color(0xFFF0F1F3),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.person_rounded,
          size: 48,
          color: Color(0xFFBDBDBD),
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FormatChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg + 2,
          vertical: AppSpacing.xs + 3,
        ),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.appPrimary.withValues(alpha: 0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(
            color: selected
                ? AppColors.appPrimary
                : const Color(0xFFE5E5E5),
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppColors.appPrimary : AppColors.secondary,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

class _StatCellData {
  final String label;
  final String value;

  const _StatCellData(this.label, this.value);
}

class _CareerStatGridCard extends StatelessWidget {
  final List<List<_StatCellData>> rows;

  const _CareerStatGridCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
        border: Border.all(color: const Color(0xFFECECEC)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLG - 1),
        child: Column(
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF0F0F0),
                ),
              SizedBox(
                height: 74,
                child: Row(
                  children: [
                    for (var c = 0; c < rows[r].length; c++)
                      Expanded(
                        child: Container(
                          decoration: c > 0
                              ? const BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: Color(0xFFF0F0F0),
                                      width: 1,
                                    ),
                                  ),
                                )
                              : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs + 2,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  rows[r][c].value,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                rows[r][c].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ],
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
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.isEmpty ? 'Failed to load player profile.' : message,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: AppColors.secondary),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.appPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSM),
                ),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String message;

  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTypography.body.copyWith(color: AppColors.secondary),
        ),
      ),
    );
  }
}
