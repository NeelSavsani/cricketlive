import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class MatchInfoScreen extends StatefulWidget {
  final String matchId;
  final int initialTab;

  const MatchInfoScreen({
    super.key,
    required this.matchId,
    this.initialTab = 0,
  });

  @override
  State<MatchInfoScreen> createState() => _MatchInfoScreenState();
}

class _MatchInfoScreenState extends State<MatchInfoScreen> {
  Map<String, dynamic>? _match;
  String _venueImage = '';
  bool _venueLoading = false;
  bool _loading = true;
  bool _fetching = false;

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
    return DefaultTabController(
      length: 5,
      initialIndex: widget.initialTab,
      child: Scaffold(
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
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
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
            ? const Center(child: CircularProgressIndicator())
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
            : Column(
                children: [
                  _teamHeader(),
                  const TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: AppColors.primary,
                    unselectedLabelColor: AppColors.secondary,
                    indicatorColor: AppColors.appPrimary,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    tabs: [
                      Tab(text: 'INFO'),
                      Tab(text: 'SQUAD'),
                      Tab(text: 'COMMENTARY'),
                      Tab(text: 'SCORE CARD'),
                      Tab(text: 'POINTS TABLE'),
                      Tab(text: 'ODDS HISTORY'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _infoTable(),
                        for (final name in [
                          'Squad',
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
    final image = ClipOval(
      child: SizedBox(
        width: 54,
        height: 54,
        child: url.isEmpty
            ? const ColoredBox(
                color: AppColors.border,
                child: Center(child: Icon(Icons.sports_cricket)),
              )
            : Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const ColoredBox(
                  color: AppColors.border,
                  child: Center(child: Icon(Icons.sports_cricket)),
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
      ('Series', _text('series')),
      ('Venue', _text('venue')),
    ];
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
                    vertical: 9,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(
                          rows[i].$1,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: AppColors.secondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          rows[i].$2.isEmpty ? '—' : rows[i].$2,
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
                if (_venueLoading)
                  const Center(child: CircularProgressIndicator()),
                Positioned(
                  left: 16,
                  right: 12,
                  bottom: 12,
                  child: Text(
                    [
                      _text('venue'),
                      _text('place'),
                    ].where((value) => value.isNotEmpty).join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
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
