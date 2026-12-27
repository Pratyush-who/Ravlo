class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.playerId,
    required this.displayName,
    required this.isAnonymous,
    required this.attemptNumber,
    required this.totalScore,
    required this.totalDurationMs,
  });

  final int rank;
  final String playerId;
  final String displayName;
  final bool isAnonymous;
  final int attemptNumber;
  final int totalScore;
  final int totalDurationMs;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      rank: (json['rank'] as num).toInt(),
      playerId: json['player_id'] as String,
      displayName: json['display_name'] as String? ?? 'Anonymous Mind',
      isAnonymous: json['is_anonymous'] as bool? ?? true,
      attemptNumber: (json['attempt_number'] as num?)?.toInt() ?? 1,
      totalScore: (json['total_score'] as num).toInt(),
      totalDurationMs: (json['total_duration_ms'] as num?)?.toInt() ?? 0,
    );
  }
}

class LeaderboardPage {
  const LeaderboardPage({
    required this.challengeDate,
    required this.totalPlayers,
    required this.entries,
  });

  final String challengeDate;
  final int totalPlayers;
  final List<LeaderboardEntry> entries;

  factory LeaderboardPage.fromJson(Map<String, dynamic> json) {
    final raw = json['entries'] as List<dynamic>? ?? const [];
    return LeaderboardPage(
      challengeDate: json['challenge_date'] as String? ?? '',
      totalPlayers: (json['total_players'] as num?)?.toInt() ?? 0,
      entries: raw
          .whereType<Map<String, dynamic>>()
          .map(LeaderboardEntry.fromJson)
          .toList(growable: false),
    );
  }
}
