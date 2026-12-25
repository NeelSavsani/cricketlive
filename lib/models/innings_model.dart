
class InningsModel {
  final int score;
  final int wicket;
  final int ball;
  final String over;

  InningsModel({
    required this.score,
    required this.wicket,
    required this.ball,
    required this.over,
  });

  factory InningsModel.fromJson(Map<String, dynamic> json) {
    return InningsModel(
      score: (json['score'] as num).toInt(),
      wicket: (json['wicket'] as num).toInt(),
      ball: (json['ball'] as num).toInt(),
      over: json['over'].toString(),
    );
  }
}

