import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class OddsHistoryTab extends StatefulWidget {
  final Map<String, dynamic>? oddsData;
  final Map<String, dynamic>? liveData;
  final Map<String, dynamic>? matchData;
  final bool isLoading;
  final bool hasError;
  final Future<void> Function() onRefresh;

  const OddsHistoryTab({
    super.key,
    required this.oddsData,
    required this.liveData,
    required this.matchData,
    required this.isLoading,
    required this.hasError,
    required this.onRefresh,
  });

  @override
  State<OddsHistoryTab> createState() => _OddsHistoryTabState();
}

class _OddsHistoryTabState extends State<OddsHistoryTab> {
  static const _activeToggleColor = AppColors.appPrimary;
  static const _backBg = Color(0xFFEBF2FE);
  static const _backFg = Color(0xFF1E64D8);
  static const _layBg = Color(0xFFFDECEC);
  static const _layFg = Color(0xFFDC4C3E);
  static const _positiveBg = Color(0xFFEAF7EF);
  static const _positiveFg = Color(0xFF1B8A4B);
  static const int _pageSize = 20;

  bool _showSessionHistory = false;
  int _selectedInning = 0; // 0 = All Innings, 1..4 = specific inning
  int _visibleCount = _pageSize;
  List<_OddsEvent> _cachedEvents = const [];
  List<int> _cachedInnings = const [];

  @override
  void initState() {
    super.initState();
    _rebuildCache();
  }

  @override
  void didUpdateWidget(covariant OddsHistoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.oddsData, widget.oddsData)) {
      _rebuildCache();
    }
  }

  void _rebuildCache() {
    _cachedEvents = _parseAllEvents(widget.oddsData);
    _cachedInnings = _availableInnings(_cachedEvents);
  }

  String _text(Map<String, dynamic>? source, String key, [String fallback = '']) {
    final value = source?[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  List<_OddsEvent> _parseAllEvents(Map<String, dynamic>? rawData) {
    if (rawData == null || rawData.isEmpty) return const [];
    final events = <_OddsEvent>[];
    rawData.forEach((inningKey, value) {
      if (value is! List) return;
      for (final overGroup in value) {
        if (overGroup is! Map) continue;
        final overs = overGroup['overs'];
        if (overs is! List) continue;
        for (final entry in overs) {
          if (entry is! Map) continue;
          events.add(
            _OddsEvent.fromJson(
              Map<String, dynamic>.from(entry),
              fallbackInning: int.tryParse(inningKey) ?? 0,
            ),
          );
        }
      }
    });
    // Sort newest first by match_odd_id / inning / overs.
    events.sort((a, b) {
      final idCmp = b.id.compareTo(a.id);
      if (idCmp != 0) return idCmp;
      final innCmp = b.inning.compareTo(a.inning);
      if (innCmp != 0) return innCmp;
      return b.oversNum.compareTo(a.oversNum);
    });
    return events;
  }

  List<int> _availableInnings(List<_OddsEvent> events) {
    final set = <int>{};
    for (final e in events) {
      if (e.inning > 0) set.add(e.inning);
    }
    final list = set.toList()..sort();
    return list;
  }

  String _ordinalInning(int inning) {
    switch (inning) {
      case 1:
        return '1st Inn';
      case 2:
        return '2nd Inn';
      case 3:
        return '3rd Inn';
      case 4:
        return '4th Inn';
      default:
        return 'Inn $inning';
    }
  }

  String _formatRate(double? value) {
    if (value == null || value <= 0) return '–';
    return value.toStringAsFixed(2);
  }

  String _formatFavTeam(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.toLowerCase().contains('draw')) return 'DRAW';
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading && widget.oddsData == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.appPrimary),
      );
    }
    if (widget.hasError && widget.oddsData == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Unable to load odds history.'),
            TextButton(
              onPressed: widget.onRefresh,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final allEvents = _cachedEvents;
    final innings = _cachedInnings;
    final activeInning =
        _selectedInning != 0 && innings.contains(_selectedInning)
        ? _selectedInning
        : 0;

    final filteredBase = activeInning == 0
        ? allEvents
        : allEvents.where((e) => e.inning == activeInning).toList();

    final displayEvents = _showSessionHistory
        ? filteredBase
              .where((e) => e.sOvr > 0 || e.sMin > 0 || e.sMax > 0)
              .toList()
        : filteredBase
              .where((e) => (e.minRate ?? 0) > 0 || (e.maxRate ?? 0) > 0)
              .toList();

    final visibleLength = displayEvents.length < _visibleCount
        ? displayEvents.length
        : _visibleCount;
    final hasMore = displayEvents.length > visibleLength;
    final remaining = displayEvents.length - visibleLength;
    final latestEvent = allEvents.isNotEmpty ? allEvents.first : null;

    return RefreshIndicator(
      color: AppColors.appPrimary,
      onRefresh: widget.onRefresh,
      child: ColoredBox(
        color: const Color(0xFFF4F5F7),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenEdges,
                AppSpacing.md,
                AppSpacing.screenEdges,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSegmentedToggle(),
                    const SizedBox(height: AppSpacing.md),
                    if (_showSessionHistory)
                      _buildLiveSessionCard(latestEvent)
                    else
                      _buildLiveOddsCard(latestEvent),
                    const SizedBox(height: AppSpacing.md),
                    _buildHistoryHeaderCard(
                      title: _showSessionHistory
                          ? 'SESSION HISTORY'
                          : 'ODDS HISTORY',
                      eventCount: displayEvents.length,
                      innings: innings,
                      activeInning: activeInning,
                    ),
                  ],
                ),
              ),
            ),
            if (displayEvents.isEmpty)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenEdges,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(AppSpacing.radiusLG),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _showSessionHistory
                          ? 'No session history available.'
                          : 'No odds history available.',
                      style: AppTypography.secondary,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenEdges,
                  0,
                  AppSpacing.screenEdges,
                  AppSpacing.listBottom,
                ),
                sliver: SliverList.builder(
                  itemCount: visibleLength + (hasMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == visibleLength) {
                      return _buildLoadMoreFooter(remaining);
                    }
                    final event = displayEvents[index];
                    final previous = index + 1 < displayEvents.length
                        ? displayEvents[index + 1]
                        : null;
                    final isLast = !hasMore && index == visibleLength - 1;
                    return _buildTimelineItem(
                      event: event,
                      previous: previous,
                      isFirst: index == 0,
                      isLast: isLast,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadMoreFooter(int remaining) {
    final nextBatch = remaining >= _pageSize ? _pageSize : remaining;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: Color(0xFFEBECEE)),
          right: BorderSide(color: Color(0xFFEBECEE)),
          bottom: BorderSide(color: Color(0xFFEBECEE)),
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusLG),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: OutlinedButton(
        onPressed: () => setState(() => _visibleCount += _pageSize),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.appPrimary,
          side: const BorderSide(color: AppColors.appPrimary),
          padding: const EdgeInsets.symmetric(vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
          ),
        ),
        child: Text(
          'View $nextBatch more',
          style: AppTypography.button,
        ),
      ),
    );
  }

  Widget _buildSegmentedToggle() {
    return Row(
      children: [
        Expanded(
          child: _togglePill(
            label: 'ODDS HISTORY',
            selected: !_showSessionHistory,
            onTap: () => setState(() {
              _showSessionHistory = false;
              _visibleCount = _pageSize;
            }),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _togglePill(
            label: 'SESSION HISTORY',
            selected: _showSessionHistory,
            onTap: () => setState(() {
              _showSessionHistory = true;
              _visibleCount = _pageSize;
            }),
          ),
        ),
      ],
    );
  }

  Widget _togglePill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(24),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? _activeToggleColor : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: selected ? null : Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : const Color(0xFF22252A),
          letterSpacing: 0.2,
        ),
      ),
    ),
  );

  Widget _buildLiveOddsCard(_OddsEvent? latestEvent) {
    final live = widget.liveData;
    final match = widget.matchData;
    final teamAShort = _text(
      live,
      'team_a_short',
      _text(match, 'team_a_short', 'TEAM A'),
    );
    final teamBShort = _text(
      live,
      'team_b_short',
      _text(match, 'team_b_short', 'TEAM B'),
    );
    final battingId = _text(live, 'batting_team');
    final teamAId = _text(live, 'team_a_id');
    final isTeamA = battingId.isEmpty ? true : battingId == teamAId;
    final liveScore = _text(
      live,
      isTeamA ? 'team_a_scores' : 'team_b_scores',
      latestEvent?.score ?? '–',
    ).replaceAll('-', '/');
    final latestTime = latestEvent?.time ?? '';

    double? parseRate(String raw) {
      final parsed = double.tryParse(raw.trim());
      return parsed != null && parsed > 0 ? parsed : null;
    }

    final favRateMin =
        parseRate(_text(live, 'min_rate')) ?? latestEvent?.minRate;
    final favRateMax =
        parseRate(_text(live, 'max_rate')) ?? latestEvent?.maxRate;
    final teamAMin = parseRate(_text(live, 'min_rate_1')) ?? favRateMin;
    final teamAMax = parseRate(_text(live, 'max_rate_1')) ?? favRateMax;
    final teamBMin = parseRate(_text(live, 'min_rate_2')) ?? favRateMin;
    final teamBMax = parseRate(_text(live, 'max_rate_2')) ?? favRateMax;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFEBECEE)),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'LIVE MATCH ODDS',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const _BlinkingSensorIcon(color: _layFg, size: 14),
              const SizedBox(width: 4),
              const Text(
                'Live Exchange Feed',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: _layFg,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.appPrimary.withValues(alpha: 0.1),
              border: Border.all(
                color: AppColors.appPrimary.withValues(alpha: 0.25),
              ),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  liveScore.isEmpty ? '–' : liveScore,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF33363B),
                  ),
                ),
                if (latestTime.isNotEmpty)
                  Text(
                    latestTime,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.secondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Row(
            children: [
              Expanded(
                child: Text(
                  'TEAM',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
              SizedBox(
                width: 82,
                child: Text(
                  'BACK (YES)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 82,
                child: Text(
                  'LAY (NO)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _liveOddsRow(teamAShort, _formatRate(teamAMin), _formatRate(teamAMax)),
          const SizedBox(height: AppSpacing.sm),
          _liveOddsRow(teamBShort, _formatRate(teamBMin), _formatRate(teamBMax)),
        ],
      ),
    );
  }

  Widget _liveOddsRow(String team, String back, String lay) => Row(
    children: [
      Expanded(
        child: Text(
          team,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      ),
      _ratePill(back, bg: _backBg, fg: _backFg, width: 82),
      const SizedBox(width: 8),
      _ratePill(lay, bg: _layBg, fg: _layFg, width: 82),
    ],
  );

  Widget _buildLiveSessionCard(_OddsEvent? latestEvent) {
    final live = widget.liveData;
    final rawSessionOvr = _text(live, 's_ovr');
    final sessionOvr = rawSessionOvr.isNotEmpty && rawSessionOvr != '0'
        ? rawSessionOvr
        : (latestEvent != null && latestEvent.sOvr > 0
              ? latestEvent.sOvr.toString()
              : '–');
    final rawMin = _text(live, 's_min');
    final rawMax = _text(live, 's_max');
    final sessionYes = rawMin.isNotEmpty && rawMin != '0'
        ? rawMin
        : (latestEvent != null && latestEvent.sMin > 0
              ? latestEvent.sMin.toString()
              : '–');
    final sessionNo = rawMax.isNotEmpty && rawMax != '0'
        ? rawMax
        : (latestEvent != null && latestEvent.sMax > 0
              ? latestEvent.sMax.toString()
              : '–');
    final isActive = sessionOvr != '–' && (sessionYes != '–' || sessionNo != '–');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFEBECEE)),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'LIVE SESSION LINES',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Icon(Icons.bolt, size: 15, color: _positiveFg),
              SizedBox(width: 2),
              Text(
                'Instant Settlement',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: _positiveFg,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Row(
            children: [
              Expanded(
                child: Text(
                  'SESSION LINE',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
              SizedBox(
                width: 82,
                child: Text(
                  'YES',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 82,
                child: Text(
                  'NO',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sessionOvr == '–'
                          ? 'No Active Session'
                          : '$sessionOvr Over Session',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isActive ? 'Active' : 'Inactive',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: isActive ? _positiveFg : AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              _ratePill(sessionYes, bg: _backBg, fg: _backFg, width: 82),
              const SizedBox(width: 8),
              _ratePill(sessionNo, bg: _layBg, fg: _layFg, width: 82),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ratePill(
    String text, {
    required Color bg,
    required Color fg,
    required double width,
  }) => Container(
    width: width,
    padding: const EdgeInsets.symmetric(vertical: 10),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMD),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: fg,
      ),
    ),
  );

  Widget _buildHistoryHeaderCard({
    required String title,
    required int eventCount,
    required List<int> innings,
    required int activeInning,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFEBECEE)),
          left: BorderSide(color: Color(0xFFEBECEE)),
          right: BorderSide(color: Color(0xFFEBECEE)),
        ),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLG),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '$eventCount events',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _inningChip(
                  label: 'All Innings',
                  selected: activeInning == 0,
                  onTap: () => setState(() {
                    _selectedInning = 0;
                    _visibleCount = _pageSize;
                  }),
                ),
                for (final inn in innings) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _inningChip(
                    label: _ordinalInning(inn),
                    selected: activeInning == inn,
                    onTap: () => setState(() {
                      _selectedInning = inn;
                      _visibleCount = _pageSize;
                    }),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _inningChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? AppColors.appPrimary : Colors.white,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(
          color: selected ? AppColors.appPrimary : const Color(0xFFE5E7EB),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : const Color(0xFF33363B),
        ),
      ),
    ),
  );

  Widget _buildTimelineItem({
    required _OddsEvent event,
    required _OddsEvent? previous,
    required bool isFirst,
    required bool isLast,
  }) {
    final double? delta;
    if (_showSessionHistory) {
      delta = previous != null && event.sOvr == previous.sOvr
          ? (event.sMax - previous.sMax).toDouble()
          : null;
    } else {
      delta =
          previous != null &&
              event.minRate != null &&
              previous.minRate != null
          ? event.minRate! - previous.minRate!
          : null;
    }
    final scoreDisplay = event.score.replaceAll('-', '/');
    final favLabel = _formatFavTeam(event.favTeam);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          left: const BorderSide(color: Color(0xFFEBECEE)),
          right: const BorderSide(color: Color(0xFFEBECEE)),
          bottom: isLast
              ? const BorderSide(color: Color(0xFFEBECEE))
              : BorderSide.none,
        ),
        borderRadius: isLast
            ? const BorderRadius.vertical(
                bottom: Radius.circular(AppSpacing.radiusLG),
              )
            : BorderRadius.zero,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Stack(
        children: [
          // Continuous timeline rail spanning full row height in one layout pass.
          Positioned(
            left: 56 + 8.25,
            top: isFirst ? 16 : 0,
            bottom: isLast ? null : 0,
            height: isLast ? 4 : null,
            child: Container(
              width: 1.5,
              color: const Color(0xFFE5E7EB),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    event.time,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 18,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.appPrimary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.appPrimary.withValues(alpha: 0.35),
                            blurRadius: 6,
                            spreadRadius: 1.5,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  margin: EdgeInsets.only(top: 4, bottom: isLast ? 14 : 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    border: Border.all(color: const Color(0xFFECEEF1)),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLG),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _eventBallBadge(event.runs),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEEFF2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _ordinalInning(event.inning),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF5F6368),
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (favLabel.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF0ED),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                favLabel,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _layFg,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          text: scoreDisplay.isEmpty ? '–' : scoreDisplay,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                          children: [
                            TextSpan(
                              text: ' · ${event.oversText} ov',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_showSessionHistory)
                        Row(
                          children: [
                            Text(
                              'Over ${event.sOvr}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.secondary,
                              ),
                            ),
                            const Spacer(),
                            _miniRateChip(
                              'YES',
                              event.sMin.toString(),
                              bg: _backBg,
                              fg: _backFg,
                            ),
                            const SizedBox(width: 6),
                            _miniRateChip(
                              'NO',
                              event.sMax.toString(),
                              bg: _layBg,
                              fg: _layFg,
                            ),
                            if (delta != null && delta != 0) ...[
                              const SizedBox(width: 6),
                              _deltaChip(delta, showArrow: false),
                            ],
                          ],
                        )
                      else
                        Row(
                          children: [
                            _miniRateChip(
                              'BACK',
                              _formatRate(event.minRate),
                              bg: _backBg,
                              fg: _backFg,
                            ),
                            const SizedBox(width: 6),
                            _miniRateChip(
                              'LAY',
                              _formatRate(event.maxRate),
                              bg: _layBg,
                              fg: _layFg,
                            ),
                            const Spacer(),
                            if (delta != null && delta.abs() >= 0.005)
                              _deltaChip(delta, showArrow: true),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _eventBallBadge(String rawRun) {
    final token = rawRun.trim().toUpperCase();
    final isWicket = token == 'W' || token.contains('OUT');
    final isFour = token == '4';
    final isSix = token == '6';
    final hasFill = isWicket || isFour || isSix;
    final bg = isWicket
        ? AppColors.ballWicket
        : isFour
        ? AppColors.ballFour
        : isSix
        ? AppColors.ballSix
        : Colors.white;

    return Container(
      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      padding: token.length > 2
          ? const EdgeInsets.symmetric(horizontal: 5)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
        border: hasFill ? null : Border.all(color: const Color(0xFFD5D9E0)),
      ),
      alignment: Alignment.center,
      child: Text(
        token.isEmpty ? '0' : token,
        style: TextStyle(
          fontSize: token.length > 2 ? 9 : 11.5,
          fontWeight: FontWeight.w600,
          color: hasFill ? Colors.white : const Color(0xFF33363B),
        ),
      ),
    );
  }

  Widget _miniRateChip(
    String label,
    String value, {
    required Color bg,
    required Color fg,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSM),
    ),
    child: Text.rich(
      TextSpan(
        text: '$label ',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          color: fg.withValues(alpha: 0.75),
        ),
        children: [
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _deltaChip(double delta, {required bool showArrow}) {
    final isPositive = delta > 0;
    final fg = isPositive ? _positiveFg : _layFg;
    final bg = isPositive ? _positiveBg : _layBg;
    final formatted =
        '${isPositive ? '+' : ''}${delta.toStringAsFixed(2)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSM),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showArrow) ...[
            Icon(
              isPositive ? Icons.north_east : Icons.south_east,
              size: 12,
              color: fg,
            ),
            const SizedBox(width: 2),
          ],
          Text(
            formatted,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _OddsEvent {
  final int id;
  final int inning;
  final String team;
  final String score;
  final String oversText;
  final double oversNum;
  final String runs;
  final double? minRate;
  final double? maxRate;
  final String favTeam;
  final int sOvr;
  final int sMin;
  final int sMax;
  final String time;

  const _OddsEvent({
    required this.id,
    required this.inning,
    required this.team,
    required this.score,
    required this.oversText,
    required this.oversNum,
    required this.runs,
    required this.minRate,
    required this.maxRate,
    required this.favTeam,
    required this.sOvr,
    required this.sMin,
    required this.sMax,
    required this.time,
  });

  factory _OddsEvent.fromJson(
    Map<String, dynamic> json, {
    required int fallbackInning,
  }) {
    String str(dynamic v) => v?.toString().trim() ?? '';
    double? dbl(dynamic v) {
      final parsed = double.tryParse(str(v));
      return parsed != null && parsed > 0 ? parsed : null;
    }

    int intVal(dynamic v) => int.tryParse(str(v)) ?? 0;

    final oversRaw = str(json['overs']);
    return _OddsEvent(
      id: intVal(json['match_odd_id']),
      inning: intVal(json['inning']) > 0
          ? intVal(json['inning'])
          : fallbackInning,
      team: str(json['team']),
      score: str(json['score']),
      oversText: oversRaw,
      oversNum: double.tryParse(oversRaw) ?? 0,
      runs: str(json['runs']),
      minRate: dbl(json['min_rate']),
      maxRate: dbl(json['max_rate']),
      favTeam: str(json['fav_team']),
      sOvr: intVal(json['s_ovr']),
      sMin: intVal(json['s_min']),
      sMax: intVal(json['s_max']),
      time: str(json['time']),
    );
  }
}

class _BlinkingSensorIcon extends StatefulWidget {
  final Color color;
  final double size;

  const _BlinkingSensorIcon({required this.color, required this.size});

  @override
  State<_BlinkingSensorIcon> createState() => _BlinkingSensorIconState();
}

class _BlinkingSensorIconState extends State<_BlinkingSensorIcon>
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
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacity,
        child: Icon(
          Icons.sensors,
          color: widget.color,
          size: widget.size,
        ),
      ),
    );
  }
}
