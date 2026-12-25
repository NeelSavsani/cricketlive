class OverScoreModel {
  final String score;
  final String over;

  OverScoreModel({
    required this.score,
    required this.over,
  });

  factory OverScoreModel.fromJson(Map<String, dynamic> json) {
    return OverScoreModel(
      score: json['score']?.toString() ?? '',
      over: json['over']?.toString() ?? '',
    );
  }
}

