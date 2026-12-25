
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String apiUrl =
      'https://api.latiyalinfotech.com/apiv3/homeList/04558782c05f9f1f1d20155200efd473';

  Future<Map<String, dynamic>> fetchMatches() async {
    try {
      final response = await http.get(
        Uri.parse(apiUrl),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception(
          'Failed to load matches: ${response.statusCode}',
        );
      }
    } catch (e) {
      throw Exception('Error fetching matches: $e');
    }
  }
}
