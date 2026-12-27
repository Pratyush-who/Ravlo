class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.installationId,
    required this.displayName,
    required this.isAnonymous,
    required this.attemptId,
    required this.score,
    required this.totalDurationMs,
  });

  final int rank;
  final String installationId;
  final String displayName;
  final bool isAnonymous;
  final String attemptId;
  final int score;
  final int totalDurationMs;

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      rank: (json['rank'] as num).toInt(),
      installationId: json['installation_id'] as String,
      displayName: json['display_name'] as String? ?? 'Anonymous Mind',
      isAnonymous: json['is_anonymous'] as bool? ?? true,
      attemptId: json['attempt_id'] as String,
      score: (json['score'] as num).toInt(),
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

class MyRankSummary {
  const MyRankSummary({
    required this.challengeDate,
    required this.totalPlayers,
    this.entry,
  });

  final String challengeDate;
  final int totalPlayers;
  final LeaderboardEntry? entry;

  factory MyRankSummary.fromJson(Map<String, dynamic> json) {
    final rawEntry = json['entry'];
    return MyRankSummary(
      challengeDate: json['challenge_date'] as String? ?? '',
      totalPlayers: (json['total_players'] as num?)?.toInt() ?? 0,
      entry: rawEntry is Map<String, dynamic>
          ? LeaderboardEntry.fromJson(rawEntry)
          : null,
    );
  }
}
