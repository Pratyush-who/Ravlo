import 'dart:convert';

import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:daily_mind/features/session/domain/session_state.dart';

class SessionRepository {
  SessionRepository({
    required this._localStore,
    required this._apiClient,
  });

  final LocalStore _localStore;
  final ApiClient _apiClient;

  static const _kActiveSessionKey = 'session.active';
  static const _kLocalAttemptsPrefix = 'session.attempts.';

  Future<ChallengeSessionState?> loadActiveSession() async {
    final raw = await _localStore.readString(_kActiveSessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return ChallengeSessionState.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveSession(ChallengeSessionState state) async {
    await _localStore.writeString(
      _kActiveSessionKey,
      jsonEncode(state.toJson()),
    );
  }

  Future<void> clearActiveSession() async {
    await _localStore.remove(_kActiveSessionKey);
  }

  Future<List<PersistedAttemptRecord>> loadLocalAttemptsForDate(
    String challengeDate,
  ) async {
    final raw =
        await _localStore.readString('$_kLocalAttemptsPrefix$challengeDate');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PersistedAttemptRecord.fromLocalJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveLocalAttempt(PersistedAttemptRecord record) async {
    final current = await loadLocalAttemptsForDate(record.challengeDate);
    final updated = [
      for (final a in current)
        if (a.attemptId != record.attemptId) a,
      record,
    ];
    await _localStore.writeString(
      '$_kLocalAttemptsPrefix${record.challengeDate}',
      jsonEncode(updated.map((e) => e.toJson()).toList(growable: false)),
    );
  }

  Future<PersistedAttemptRecord> submitAttemptRemote(
    ChallengeSessionState session,
  ) async {
    final data = await _apiClient.post(
      '/api/v1/attempts/submit',
      data: {
        'attempt_id': session.attemptId,
        'challenge_date': session.challengeDate,
        'idempotency_key': session.idempotencyKey,
        'client_reported_score': session.totalScore,
        'started_at': session.startedAt,
        'results': session.completedResults
            .map((r) => {
                  'game_id': r.gameId,
                  'client_score': r.score,
                  'duration_ms': r.durationMs,
                  'evidence': r.evidence,
                })
            .toList(growable: false),
      },
    );
    final attemptJson = data['attempt'] as Map<String, dynamic>;
    final record = PersistedAttemptRecord.fromServerJson(attemptJson);
    await saveLocalAttempt(record);
    return record;
  }

  Future<List<PersistedAttemptRecord>> fetchRemoteHistory({
    String? date,
    int limit = 30,
  }) async {
    final data = await _apiClient.get(
      '/api/v1/attempts/history',
      queryParameters: {
        'limit': limit,
        if (date != null && date.isNotEmpty) 'date': date,
      },
    );
    final raw = data['attempts'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PersistedAttemptRecord.fromServerJson)
        .toList(growable: false);
  }
}
