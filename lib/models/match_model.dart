
import 'innings_model.dart';
import 'over_score_model.dart';

class MatchModel {
  // Match information
  final int matchId;
  final int seriesId;
  final int isHundred;
  final String series;
  final String matchDate;
  final String matchTime;
  final String dateTime;
  final String matchNumber;
  final int venueId;
  final String venue;
  final String toss;
  final String seriesType;
  final String matchType;
  final String matchStatus;
  final String favTeam;

  // Match rates
  final double? minRate;
  final double? minProb;
  final double? maxRate;
  final double? maxProb;

  final double? minRate1;
  final double? minProb1;
  final double? maxRate1;
  final double? maxProb1;

  final double? minRate2;
  final double? minProb2;
  final double? maxRate2;
  final double? maxProb2;

  // Session information
  final String sMax;
  final String sMin;
  final String sOvr;
  final dynamic session;
  final String result;

  // Team A information
  final int teamAId;
  final String teamA;
  final String teamAShort;
  final String teamAImg;

  // Team B information
  final int teamBId;
  final String teamB;
  final String teamBShort;
  final String teamBImg;

  // Nested innings scores
  final Map<String, InningsModel>? teamAScore;
  final Map<String, InningsModel>? teamBScore;

  // Current match information
  final String? battingTeam;
  final String? bowlingTeam;
  final int? currentInning;

  // Team A score summary
  final String teamAScores;
  final String teamAOver;
  final List<OverScoreModel> teamAScoresOver;

  // Team B score summary
  final String teamBScores;
  final String teamBOver;
  final List<OverScoreModel> teamBScoresOver;

  // Additional match information
  final String needRunBall;
  final String trailLead;
  final int? testStumps;

  MatchModel({
    required this.matchId,
    required this.seriesId,
    required this.isHundred,
    required this.series,
    required this.matchDate,
    required this.matchTime,
    required this.dateTime,
    required this.matchNumber,
    required this.venueId,
    required this.venue,
    required this.toss,
    required this.seriesType,
    required this.matchType,
    required this.matchStatus,
    required this.favTeam,
    this.minRate,
    this.minProb,
    this.maxRate,
    this.maxProb,
    this.minRate1,
    this.minProb1,
    this.maxRate1,
    this.maxProb1,
    this.minRate2,
    this.minProb2,
    this.maxRate2,
    this.maxProb2,
    required this.sMax,
    required this.sMin,
    required this.sOvr,
    this.session,
    required this.result,
    required this.teamAId,
    required this.teamA,
    required this.teamAShort,
    required this.teamAImg,
    required this.teamBId,
    required this.teamB,
    required this.teamBShort,
    required this.teamBImg,
    this.teamAScore,
    this.teamBScore,
    this.battingTeam,
    this.bowlingTeam,
    this.currentInning,
    required this.teamAScores,
    required this.teamAOver,
    required this.teamAScoresOver,
    required this.teamBScores,
    required this.teamBOver,
    required this.teamBScoresOver,
    required this.needRunBall,
    required this.trailLead,
    this.testStumps,
  });

  factory MatchModel.fromJson(Map<String, dynamic> json) {
    double? parseDouble(dynamic value) {
      if (value == null) return null;
      return double.tryParse(value.toString());
    }

    int? parseInt(dynamic value) {
      if (value == null) return null;
      return int.tryParse(value.toString());
    }

    String parseString(dynamic value) {
      return value?.toString() ?? '';
    }

    Map<String, InningsModel>? parseInnings(dynamic value) {
      if (value is! Map) return null;

      final result = <String, InningsModel>{};

      value.forEach((key, innings) {
        if (key.toString() != 'team_id' && innings is Map) {
          result[key.toString()] = InningsModel.fromJson(
            Map<String, dynamic>.from(innings),
          );
        }
      });

      return result;
    }

    List<OverScoreModel> parseOvers(dynamic value) {
      if (value is! List) return [];

      return value
          .whereType<Map>()
          .map(
            (item) => OverScoreModel.fromJson(
          Map<String, dynamic>.from(item),
        ),
      )
          .toList();
    }

    return MatchModel(
      matchId: parseInt(json['match_id']) ?? 0,
      seriesId: parseInt(json['series_id']) ?? 0,
      isHundred: parseInt(json['is_hundred']) ?? 0,
      series: parseString(json['series']),
      matchDate: parseString(json['match_date']),
      matchTime: parseString(json['match_time']),
      dateTime: parseString(json['date_time']),
      matchNumber: parseString(json['matchs']),
      venueId: parseInt(json['venue_id']) ?? 0,
      venue: parseString(json['venue']),
      toss: parseString(json['toss']),
      seriesType: parseString(json['series_type']),
      matchType: parseString(json['match_type']),
      matchStatus: parseString(json['match_status']),
      favTeam: parseString(json['fav_team']),

      minRate: parseDouble(json['min_rate']),
      minProb: parseDouble(json['min_prob']),
      maxRate: parseDouble(json['max_rate']),
      maxProb: parseDouble(json['max_prob']),

      minRate1: parseDouble(json['min_rate_1']),
      minProb1: parseDouble(json['min_prob_1']),
      maxRate1: parseDouble(json['max_rate_1']),
      maxProb1: parseDouble(json['max_prob_1']),

      minRate2: parseDouble(json['min_rate_2']),
      minProb2: parseDouble(json['min_prob_2']),
      maxRate2: parseDouble(json['max_rate_2']),
      maxProb2: parseDouble(json['max_prob_2']),

      sMax: parseString(json['s_max']),
      sMin: parseString(json['s_min']),
      sOvr: parseString(json['s_ovr']),
      session: json['session'],
      result: parseString(json['result']),

      teamAId: parseInt(json['team_a_id']) ?? 0,
      teamA: parseString(json['team_a']),
      teamAShort: parseString(json['team_a_short']),
      teamAImg: parseString(json['team_a_img']),

      teamBId: parseInt(json['team_b_id']) ?? 0,
      teamB: parseString(json['team_b']),
      teamBShort: parseString(json['team_b_short']),
      teamBImg: parseString(json['team_b_img']),

      teamAScore: parseInnings(json['team_a_score']),
      teamBScore: parseInnings(json['team_b_score']),

      battingTeam: json['batting_team']?.toString(),
      bowlingTeam: json['balling_team']?.toString(),
      currentInning: parseInt(json['current_inning']),

      teamAScores: parseString(json['team_a_scores']),
      teamAOver: parseString(json['team_a_over']),
      teamAScoresOver: parseOvers(json['team_a_scores_over']),

      teamBScores: parseString(json['team_b_scores']),
      teamBOver: parseString(json['team_b_over']),
      teamBScoresOver: parseOvers(json['team_b_scores_over']),

      needRunBall: parseString(json['need_run_ball']),
      trailLead: parseString(json['trail_lead']),

      testStumps: parseInt(json['test_stumps']),
    );
  }
}
