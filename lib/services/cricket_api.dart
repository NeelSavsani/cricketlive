import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'cricket_api.g.dart';

@RestApi(baseUrl: 'https://api.latiyalinfotech.com/apiv3/')
abstract class CricketApi {
  factory CricketApi(Dio dio, {String? baseUrl}) = _CricketApi;

  @GET('homeList/{key}')
  Future<dynamic> fetchMatches(@Path('key') String key);

  @GET('liveMatchList/{key}')
  Future<dynamic> fetchLiveMatches(@Path('key') String key);

  @GET('upcomingMatches/{key}')
  Future<dynamic> fetchUpcomingMatches(@Path('key') String key);

  @GET('recentMatches/{key}')
  Future<dynamic> fetchRecentMatches(@Path('key') String key);

  @GET('news/{key}')
  Future<dynamic> fetchNews(
    @Path('key') String key,
    @Query('Host') String host,
  );

  @POST('matchInfo/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchMatchInfo(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('LiveMatch/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchLiveMatch(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('Commentary/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchCommentary(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('scorecardByMatchId/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchScorecard(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('matchOddHistoryV1/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchOddsHistory(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('venuesDetail/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchVenueDetail(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('venue_id') String venueId,
  );

  @POST('squadsByMatchId/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchSquads(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('playingXiByMatchId/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchPlayingXi(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('benchPlayersByMatchId/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchBenchPlayers(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('impactPlayersByMatchId/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchImpactPlayers(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('match_id') String matchId,
  );

  @POST('playerInfo/{key}')
  @FormUrlEncoded()
  Future<dynamic> fetchPlayerInfo(
    @Path('key') String key,
    @Header('Host') String host,
    @Field('player_id') String playerId,
  );
}
