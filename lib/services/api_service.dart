import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/news_model.dart';

class ApiService {
  static const String apiUrl =
      'https://api.latiyalinfotech.com/apiv3/homeList/04558782c05f9f1f1d20155200efd473';

  static final Uri newsUrl = Uri.https(
    'api.latiyalinfotech.com',
    '/apiv3/news/04558782c05f9f1f1d20155200efd473',
    {'Host': 'api.latiyalinfotech.com'},
  );

  Future<List<NewsModel>> fetchNews() async {
    final response = await http
        .get(newsUrl)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Failed to load news: ${response.statusCode}');
    }

    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Invalid news response');
    }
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

  Future<Map<String, dynamic>> fetchMatches() async {
    try {
      final response = await http
          .get(Uri.parse(apiUrl))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load matches: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching matches: $e');
    }
  }
}
