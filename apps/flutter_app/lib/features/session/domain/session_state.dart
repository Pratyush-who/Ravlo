import 'package:daily_mind/features/challenges/domain/daily_challenge.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';

/// Explicit state machine governing one Daily Mind 5-game attempt.
enum SessionPhase {
  ready,
  instructions,
  countdown,
  playing,
  gameCompleted,
  nextGame,
  challengeCompleted,
  syncPending,
  synced,
}

class PersistedAttemptRecord {
  const PersistedAttemptRecord({
    required this.attemptId,
    required this.challengeDate,
    required this.attemptNumber,
    required this.idempotencyKey,
    required this.totalScore,
    required this.totalDurationMs,
    required this.validationStatus,
    required this.results,
    this.startedAt,
    this.completedAt,
    this.isLocalPending = false,
  });

  final String attemptId;
  final String challengeDate;
  final int attemptNumber;
  final String idempotencyKey;
  final int totalScore;
  final int totalDurationMs;
  final String validationStatus; // pending | accepted | flagged | rejected
  final List<GameCompletionPayload> results;
  final String? startedAt;
  final String? completedAt;
  final bool isLocalPending;

  Map<String, dynamic> toJson() => {
        'attempt_id': attemptId,
        'challenge_date': challengeDate,
        'attempt_number': attemptNumber,
        'idempotency_key': idempotencyKey,
        'total_score': totalScore,
        'total_duration_ms': totalDurationMs,
        'validation_status': validationStatus,
        'started_at': startedAt,
        'completed_at': completedAt,
        'is_local_pending': isLocalPending,
        'results': results.map((r) => r.toJson()).toList(growable: false),
      };

  factory PersistedAttemptRecord.fromLocalJson(Map<String, dynamic> json) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return PersistedAttemptRecord(
      attemptId: json['attempt_id'] as String,
      challengeDate: json['challenge_date'] as String? ?? '',
      attemptNumber: (json['attempt_number'] as num?)?.toInt() ?? 1,
      idempotencyKey: json['idempotency_key'] as String? ?? '',
      totalScore: (json['total_score'] as num?)?.toInt() ?? 0,
      totalDurationMs: (json['total_duration_ms'] as num?)?.toInt() ?? 0,
      validationStatus: json['validation_status'] as String? ?? 'pending',
      startedAt: json['started_at'] as String?,
      completedAt: json['completed_at'] as String?,
      isLocalPending: json['is_local_pending'] as bool? ?? true,
      results: raw
          .whereType<Map<String, dynamic>>()
          .map(GameCompletionPayload.fromJson)
          .toList(growable: false),
    );
  }

  factory PersistedAttemptRecord.fromServerJson(Map<String, dynamic> json) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return PersistedAttemptRecord(
      attemptId: json['id'] as String,
      challengeDate: json['challenge_date'] as String? ?? '',
      attemptNumber: (json['attempt_number'] as num?)?.toInt() ?? 1,
      idempotencyKey: json['idempotency_key'] as String? ?? '',
      totalScore: (json['total_score'] as num?)?.toInt() ?? 0,
      totalDurationMs: (json['total_duration_ms'] as num?)?.toInt() ?? 0,
      validationStatus: json['validation_status'] as String? ?? 'accepted',
      startedAt: json['started_at'] as String?,
      completedAt: json['completed_at'] as String?,
      isLocalPending: false,
      results: raw
          .whereType<Map<String, dynamic>>()
          .map((r) => GameCompletionPayload(
                gameId: r['game_id'] as String,
                score: (r['score'] as num).toInt(),
                durationMs: (r['duration_ms'] as num?)?.toInt() ?? 0,
                evidence: r['evidence'] is Map<String, dynamic>
                    ? r['evidence'] as Map<String, dynamic>
                    : const {},
              ))
          .toList(growable: false),
    );
  }
}

class ChallengeSessionState {
  const ChallengeSessionState({
    this.phase = SessionPhase.ready,
    this.challengeDate = '',
    this.challengeId = '',
    this.attemptId,
    this.attemptNumber = 0,
    this.idempotencyKey,
    this.startedAt,
    this.games = const [],
    this.currentGameIndex = 0,
    this.completedResults = const [],
    this.countdownSeconds = 3,
    this.validationStatus = 'pending',
    this.syncError,
    this.isPractice = false,
  });

  final SessionPhase phase;
  final String challengeDate;
  final String challengeId;
  final String? attemptId;
  final int attemptNumber;
  final String? idempotencyKey;
  final String? startedAt;
  final List<MiniGame> games;
  final int currentGameIndex;
  final List<GameCompletionPayload> completedResults;
  final int countdownSeconds;
  final String validationStatus;
  final String? syncError;
  final bool isPractice;

  bool get hasActiveAttempt =>
      attemptId != null &&
      phase != SessionPhase.ready &&
      phase != SessionPhase.synced;

  MiniGame? get currentGame {
    if (games.isEmpty || currentGameIndex < 0 || currentGameIndex >= games.length) {
      return null;
    }
    return games[currentGameIndex];
  }

  GameCompletionPayload? get lastResult =>
      completedResults.isEmpty ? null : completedResults.last;

  int get totalScore =>
      completedResults.fold<int>(0, (sum, r) => sum + r.score).clamp(0, 100);

  int get totalDurationMs =>
      completedResults.fold<int>(0, (sum, r) => sum + r.durationMs);

  bool get isComplete =>
      games.isNotEmpty && completedResults.length >= games.length;

  ChallengeSessionState copyWith({
    SessionPhase? phase,
    String? challengeDate,
    String? challengeId,
    String? attemptId,
    int? attemptNumber,
    String? idempotencyKey,
    String? startedAt,
    List<MiniGame>? games,
    int? currentGameIndex,
    List<GameCompletionPayload>? completedResults,
    int? countdownSeconds,
    String? validationStatus,
    String? syncError,
    bool clearSyncError = false,
  }) {
    return ChallengeSessionState(
      phase: phase ?? this.phase,
      challengeDate: challengeDate ?? this.challengeDate,
      challengeId: challengeId ?? this.challengeId,
      attemptId: attemptId ?? this.attemptId,
      attemptNumber: attemptNumber ?? this.attemptNumber,
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      startedAt: startedAt ?? this.startedAt,
      games: games ?? this.games,
      currentGameIndex: currentGameIndex ?? this.currentGameIndex,
      completedResults: completedResults ?? this.completedResults,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      validationStatus: validationStatus ?? this.validationStatus,
      syncError: clearSyncError ? null : (syncError ?? this.syncError),
    );
  }

  Map<String, dynamic> toJson() => {
        'phase': phase.name,
        'challenge_date': challengeDate,
        'challenge_id': challengeId,
        'attempt_id': attemptId,
        'attempt_number': attemptNumber,
        'idempotency_key': idempotencyKey,
        'started_at': startedAt,
        'games': games.map((g) => g.toJson()).toList(growable: false),
        'current_game_index': currentGameIndex,
        'completed_results':
            completedResults.map((r) => r.toJson()).toList(growable: false),
        'validation_status': validationStatus,
        'sync_error': syncError,
      };

  factory ChallengeSessionState.fromJson(Map<String, dynamic> json) {
    final phaseName = json['phase'] as String? ?? 'ready';
    final phase = SessionPhase.values.firstWhere(
      (p) => p.name == phaseName,
      orElse: () => SessionPhase.ready,
    );
    final rawGames = json['games'] as List<dynamic>? ?? const [];
    final rawResults = json['completed_results'] as List<dynamic>? ?? const [];

    return ChallengeSessionState(
      phase: phase,
      challengeDate: json['challenge_date'] as String? ?? '',
      challengeId: json['challenge_id'] as String? ?? '',
      attemptId: json['attempt_id'] as String?,
      attemptNumber: (json['attempt_number'] as num?)?.toInt() ?? 0,
      idempotencyKey: json['idempotency_key'] as String?,
      startedAt: json['started_at'] as String?,
      games: rawGames
          .whereType<Map<String, dynamic>>()
          .map(MiniGame.fromJson)
          .toList(growable: false),
      currentGameIndex: (json['current_game_index'] as num?)?.toInt() ?? 0,
      completedResults: rawResults
          .whereType<Map<String, dynamic>>()
          .map(GameCompletionPayload.fromJson)
          .toList(growable: false),
      validationStatus: json['validation_status'] as String? ?? 'pending',
      syncError: json['sync_error'] as String?,
    );
  }

  static ChallengeSessionState startForChallenge(
    DailyChallenge challenge, {
    required String attemptId,
    required int attemptNumber,
    required String idempotencyKey,
  }) {
    return ChallengeSessionState(
      phase: SessionPhase.instructions,
      challengeDate: challenge.challengeDate,
      challengeId: challenge.id,
      attemptId: attemptId,
      attemptNumber: attemptNumber,
      idempotencyKey: idempotencyKey,
      startedAt: DateTime.now().toUtc().toIso8601String(),
      games: challenge.games,
      currentGameIndex: 0,
      completedResults: const [],
      countdownSeconds: 3,
      validationStatus: 'pending',
    );
  }
}
