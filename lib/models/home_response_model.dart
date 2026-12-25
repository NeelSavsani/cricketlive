import 'match_model.dart';

class HomeResponseModel {
  final bool status;
  final String data;
  final List<MatchModel> matches;
  final int live_count;

  HomeResponseModel({
    required this.status,
    required this.data,
    required this.matches,
    required this.live_count,
  });

  factory HomeResponseModel.fromJson(Map<String, dynamic> json) {
    return HomeResponseModel(
      status: json['status'] as bool,
      data: json['data'] as String,
      matches: (json['data'] as List)
          .map((match) => MatchModel.fromJson(match))
          .toList(),
      live_count: (json['live_count'] as num).toInt(),
    );
  }
}
