import 'package:dio/dio.dart';

import '../models/news_model.dart';
import 'cricket_api.dart';

class ApiService {
  static const _apiKey = '04558782c05f9f1f1d20155200efd473';
  static const _host = 'api.latiyalinfotech.com';
  static const Duration autoRefreshInterval = Duration(milliseconds: 850);

  // Reuse the client across refreshes and screens.
  static final CricketApi _defaultClient = CricketApi(
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        responseType: ResponseType.json,
      ),
    ),
  );

  final CricketApi _client;

  ApiService({CricketApi? client}) : _client = client ?? _defaultClient;

  Map<String, dynamic> _jsonObject(dynamic value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid API response');
    }
    return value;
  }

  Future<List<NewsModel>> fetchNews() async {
    final body = _jsonObject(await _client.fetchNews(_apiKey, _host));
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load news');
    }

    final data = body['data'];
    if (data is! List) {
      throw const FormatException('Invalid news data');
    }
    return data
        .map((item) => NewsModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> fetchMatches() async =>
      _jsonObject(await _client.fetchMatches(_apiKey));

  Future<Map<String, dynamic>> fetchLiveMatches() async =>
      _jsonObject(await _client.fetchLiveMatches(_apiKey));

  Future<Map<String, dynamic>> fetchUpcomingMatches() async =>
      _jsonObject(await _client.fetchUpcomingMatches(_apiKey));

  Future<Map<String, dynamic>> fetchRecentMatches() async =>
      _jsonObject(await _client.fetchRecentMatches(_apiKey));

  Future<Map<String, dynamic>> fetchMatchInfo(String matchId) async {
    final body = _jsonObject(
      await _client.fetchMatchInfo(_apiKey, _host, matchId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load match info');
    }
    return _jsonObject(body['data']);
  }

  Future<Map<String, dynamic>> fetchLiveMatch(String matchId) async {
    final body = _jsonObject(
      await _client.fetchLiveMatch(_apiKey, _host, matchId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load live match');
    }
    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is List && data.isNotEmpty) {
      return _jsonObject(data.first);
    }
    throw const FormatException('Invalid live match data');
  }

  Future<Map<String, dynamic>> fetchCommentary(String matchId) async {
    final body = _jsonObject(
      await _client.fetchCommentary(_apiKey, _host, matchId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load commentary');
    }
    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchScorecard(String matchId) async {
    final body = _jsonObject(
      await _client.fetchScorecard(_apiKey, _host, matchId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load scorecard');
    }
    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchOddsHistory(String matchId) async {
    final body = _jsonObject(
      await _client.fetchOddsHistory(_apiKey, _host, matchId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load odds history');
    }
    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> fetchVenueDetail(String venueId) async {
    final body = _jsonObject(
      await _client.fetchVenueDetail(_apiKey, _host, venueId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load venue details');
    }

    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is List && data.isNotEmpty) {
      return _jsonObject(data.first);
    }
    throw const FormatException('Invalid venue details');
  }

  Future<dynamic> fetchSquads(String matchId) async {
    return _fetchSquadData(
      () => _client.fetchSquads(_apiKey, _host, matchId),
      'Failed to load squads',
    );
  }

  Future<dynamic> fetchPlayingXi(String matchId) async {
    return _fetchSquadData(
      () => _client.fetchPlayingXi(_apiKey, _host, matchId),
      'Failed to load Playing XI',
    );
  }

  Future<dynamic> fetchBenchPlayers(String matchId) async {
    return _fetchSquadData(
      () => _client.fetchBenchPlayers(_apiKey, _host, matchId),
      'Failed to load bench players',
    );
  }

  Future<dynamic> fetchImpactPlayers(String matchId) async {
    return _fetchSquadData(
      () => _client.fetchImpactPlayers(_apiKey, _host, matchId),
      'Failed to load impact players',
    );
  }

  Future<Map<String, dynamic>> fetchPlayerInfo(String playerId) async {
    final body = _jsonObject(
      await _client.fetchPlayerInfo(_apiKey, _host, playerId),
    );
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? 'Failed to load player profile');
    }
    final data = body['data'];
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  Future<dynamic> _fetchSquadData(
    Future<dynamic> Function() request,
    String errorMessage,
  ) async {
    final body = _jsonObject(await request());
    if (body['status'] != true) {
      throw Exception(body['msg'] ?? errorMessage);
    }
    return body['data'];
  }
}
