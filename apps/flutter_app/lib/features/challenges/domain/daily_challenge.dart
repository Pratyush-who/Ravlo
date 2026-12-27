import 'package:daily_mind/features/challenges/domain/mini_game.dart';

class DailyChallenge {
  const DailyChallenge({
    required this.id,
    required this.challengeDate,
    required this.totalMaxScore,
    required this.maxAttempts,
    required this.games,
  });

  final String id;
  final String challengeDate;
  final int totalMaxScore;
  final int maxAttempts;
  final List<MiniGame> games;

  factory DailyChallenge.fromJson(Map<String, dynamic> json) {
    final rawGames = json['games'] as List<dynamic>? ?? const [];
    return DailyChallenge(
      id: json['id'] as String,
      challengeDate: json['challenge_date'] as String,
      totalMaxScore: (json['total_max_score'] as num?)?.toInt() ?? 100,
      maxAttempts: (json['max_attempts'] as num?)?.toInt() ?? 3,
      games: rawGames
          .whereType<Map<String, dynamic>>()
          .map(MiniGame.fromJson)
          .toList(growable: false),
    );
  }
}
