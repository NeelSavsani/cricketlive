import 'package:cricketlive/services/api_service.dart';
import 'package:cricketlive/services/cricket_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late ApiService service;
  late RequestOptions request;
  dynamic response;

  setUp(() {
    dio = Dio(BaseOptions(responseType: ResponseType.json));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          request = options;
          handler.resolve(Response(requestOptions: options, data: response));
        },
      ),
    );
    service = ApiService(client: CricketApi(dio));
  });

  tearDown(() => dio.close());

  test('fetches matches through the Retrofit client', () async {
    response = {'status': true, 'data': <dynamic>[]};
    final result = await service.fetchMatches();
    expect(result['status'], isTrue);
    expect(request.method, 'GET');
    expect(request.uri.host, 'api.latiyalinfotech.com');
    expect(request.uri.path, startsWith('/apiv3/homeList/'));
  });

  test('fetches and parses news with the Host query parameter', () async {
    response = {
      'status': true,
      'data': [
        {
          'news_id': 12,
          'title': 'Headline',
          'content': ['<p>Article</p>'],
        },
      ],
    };
    final news = await service.fetchNews();
    expect(news.single.newsId, 12);
    expect(news.single.content, ['<p>Article</p>']);
    expect(request.uri.path, startsWith('/apiv3/news/'));
    expect(request.uri.queryParameters['Host'], 'api.latiyalinfotech.com');
  });

  test('rejects invalid responses', () async {
    response = 'invalid';
    await expectLater(service.fetchMatches(), throwsFormatException);
    response = {'status': false, 'msg': 'Unavailable'};
    await expectLater(service.fetchNews(), throwsException);
  });

  test('fetches match info with a URL-encoded match ID', () async {
    response = {
      'status': true,
      'data': {'series': 'Tour', 'venue': 'Ground'},
    };
    final match = await service.fetchMatchInfo('16013');
    expect(match['series'], 'Tour');
    expect(request.method, 'POST');
    expect(request.uri.path, startsWith('/apiv3/matchInfo/'));
    expect(request.headers['Host'], 'api.latiyalinfotech.com');
    expect(request.contentType, 'application/x-www-form-urlencoded');
    expect(request.data, {'match_id': '16013'});
  });
}
