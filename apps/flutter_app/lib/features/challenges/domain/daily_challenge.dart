import 'package:daily_mind/features/challenges/domain/mini_game.dart';

class DailyChallenge {
  const DailyChallenge({
    required this.id,
    required this.challengeDate,
    required this.status,
    required this.configVersion,
    required this.challengeSeed,
    required this.totalMaxScore,
    required this.maxAttempts,
    required this.games,
    this.isFromCache = false,
  });

  final String id;
  final String challengeDate;
  final String status;
  final int configVersion;
  final String challengeSeed;
  final int totalMaxScore;
  final int maxAttempts;
  final List<MiniGame> games;
  final bool isFromCache;

  factory DailyChallenge.fromJson(
    Map<String, dynamic> json, {
    bool isFromCache = false,
  }) {
    final rawGames = json['games'] as List<dynamic>? ?? const [];
    return DailyChallenge(
      id: json['id'] as String,
      challengeDate: json['challenge_date'] as String,
      status: json['status'] as String? ?? 'published',
      configVersion: (json['config_version'] as num?)?.toInt() ?? 1,
      challengeSeed: json['challenge_seed'] as String? ?? '',
      totalMaxScore: (json['total_max_score'] as num?)?.toInt() ?? 100,
      maxAttempts: (json['max_attempts'] as num?)?.toInt() ?? 3,
      games: rawGames
          .whereType<Map<String, dynamic>>()
          .map(MiniGame.fromJson)
          .toList(growable: false),
      isFromCache: isFromCache,
    );
  }
}
