import 'dart:async';

import 'package:daily_mind/core/errors/app_exception.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/core/sync/sync_operation.dart';
import 'package:daily_mind/core/sync/sync_queue_service.dart';
import 'package:daily_mind/features/challenges/domain/daily_challenge.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/game_registry.dart';
import 'package:daily_mind/features/session/data/session_repository.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:daily_mind/features/session/domain/session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Registry containing all 10 playable Daily Mind mini-games.
final gameHostRegistryProvider = Provider<GameHostRegistry>((ref) {
  return buildDailyMindGameRegistry();
});

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return SessionRepository(
    localStore: ref.watch(localStoreProvider),
    apiClient: ref.watch(apiClientProvider),
  );
});

final attemptHistoryProvider =
    FutureProvider<List<PersistedAttemptRecord>>((ref) async {
  final token = ref.watch(installationTokenHolderProvider);
  if (token == null || token.isEmpty) return const [];
  return ref.watch(sessionRepositoryProvider).fetchRemoteHistory();
});

final todayLocalAttemptsProvider =
    FutureProvider.family<List<PersistedAttemptRecord>, String>(
        (ref, challengeDate) async {
  return ref
      .watch(sessionRepositoryProvider)
      .loadLocalAttemptsForDate(challengeDate);
});

class ChallengeSessionController extends Notifier<ChallengeSessionState> {
  Timer? _countdownTimer;

  @override
  ChallengeSessionState build() {
    ref.onDispose(() => _countdownTimer?.cancel());
    return const ChallengeSessionState();
  }

  /// Restores any persisted in-progress or sync-pending session on app startup.
  Future<void> restore() async {
    final saved =
        await ref.read(sessionRepositoryProvider).loadActiveSession();
    if (saved != null) {
      // Never auto-resume mid-countdown; pause safely back at instructions.
      if (saved.phase == SessionPhase.countdown) {
        state = saved.copyWith(phase: SessionPhase.instructions);
      } else {
        state = saved;
      }
    }
  }

  /// Starts a new attempt using a preallocated offline UUID (no per-game network call required).
  Future<bool> startNewAttempt(DailyChallenge challenge) async {
    final repo = ref.read(sessionRepositoryProvider);
    final localAttempts =
        await repo.loadLocalAttemptsForDate(challenge.challengeDate);

    if (localAttempts.length >= challenge.maxAttempts) {
      return false;
    }

    final attemptId = const Uuid().v4();
    final attemptNumber = localAttempts.length + 1;
    final idempotencyKey =
        'dm-${challenge.challengeDate}-$attemptNumber-$attemptId';

    final next = ChallengeSessionState.startForChallenge(
      challenge,
      attemptId: attemptId,
      attemptNumber: attemptNumber,
      idempotencyKey: idempotencyKey,
    );
    state = next;
    await repo.saveActiveSession(next);
    return true;
  }

  /// Launches a clearly labeled local-only offline practice run when no daily
  /// challenge is cached. Never submits to the backend or leaderboard.
  void startOfflinePractice() {
    final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    final seedBase = 'practice-$today';
    final practiceGames = [
      MiniGame(
        id: 'practice-perfect-circle',
        slug: 'perfect-circle',
        name: 'Perfect Circle',
        category: 'precision',
        description: 'Draw the most accurate freehand circle.',
        maxScore: 20,
        position: 1,
        gameSeed: '$seedBase-1',
      ),
      MiniGame(
        id: 'practice-reflex-tap',
        slug: 'reflex-tap',
        name: 'Reflex Tap',
        category: 'reaction',
        description: 'Tap immediately when the target cue flips.',
        maxScore: 20,
        position: 2,
        gameSeed: '$seedBase-2',
      ),
      MiniGame(
        id: 'practice-count',
        slug: 'count',
        name: 'Count',
        category: 'perception',
        description: 'Estimate the exact number of flashed dots.',
        maxScore: 20,
        position: 3,
        gameSeed: '$seedBase-3',
      ),
      MiniGame(
        id: 'practice-angle',
        slug: 'angle',
        name: 'Angle',
        category: 'spatial',
        description: 'Estimate the angle between two rays.',
        maxScore: 20,
        position: 4,
        gameSeed: '$seedBase-4',
      ),
      MiniGame(
        id: 'practice-mental-rotation',
        slug: 'mental-rotation',
        name: 'Mental Rotation',
        category: 'spatial',
        description: 'Pick the rotated copy of the reference shape.',
        maxScore: 20,
        position: 5,
        gameSeed: '$seedBase-5',
      ),
    ];

    state = ChallengeSessionState(
      phase: SessionPhase.instructions,
      challengeDate: today,
      challengeId: 'offline-practice',
      attemptId: 'practice-${const Uuid().v4()}',
      attemptNumber: 0,
      games: practiceGames,
      currentGameIndex: 0,
      completedResults: const [],
      isPractice: true,
    );
  }

  /// Transitions from instructions -> 3..2..1 countdown -> playing.
  void beginCountdown() {
    _countdownTimer?.cancel();
    state = state.copyWith(
      phase: SessionPhase.countdown,
      countdownSeconds: 3,
      clearSyncError: true,
    );

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = state.countdownSeconds - 1;
      if (remaining <= 0) {
        timer.cancel();
        state = state.copyWith(
          phase: SessionPhase.playing,
          countdownSeconds: 0,
        );
        unawaited(
          ref.read(sessionRepositoryProvider).saveActiveSession(state),
        );
      } else {
        state = state.copyWith(countdownSeconds: remaining);
      }
    });
  }

  /// Records a completed game result and persists progress immediately.
  Future<void> completeCurrentGame(GameCompletionPayload payload) async {
    _countdownTimer?.cancel();
    final updatedResults = [...state.completedResults, payload];
    final next = state.copyWith(
      phase: SessionPhase.gameCompleted,
      completedResults: updatedResults,
    );
    state = next;
    await ref.read(sessionRepositoryProvider).saveActiveSession(next);
  }

  /// Advances to the next game or finalizes the 5-game daily challenge.
  Future<void> advanceAfterGameResult() async {
    final nextIndex = state.currentGameIndex + 1;
    if (nextIndex < state.games.length) {
      final next = state.copyWith(
        phase: SessionPhase.nextGame,
        currentGameIndex: nextIndex,
      );
      state = next;
      await ref.read(sessionRepositoryProvider).saveActiveSession(next);
      // Immediately enter instructions for the next game.
      final instructionsState = next.copyWith(phase: SessionPhase.instructions);
      state = instructionsState;
      await ref
          .read(sessionRepositoryProvider)
          .saveActiveSession(instructionsState);
      return;
    }

    await _finalizeAndSync();
  }

  Future<void> _finalizeAndSync() async {
    if (state.isPractice) {
      state = state.copyWith(
        phase: SessionPhase.challengeCompleted,
        validationStatus: 'practice',
      );
      return;
    }

    final repo = ref.read(sessionRepositoryProvider);
    final completed = state.copyWith(
      phase: SessionPhase.challengeCompleted,
      validationStatus: 'pending',
    );
    state = completed;
    await repo.saveActiveSession(completed);

    // Save locally immediately so progress is never lost offline.
    await repo.saveLocalAttempt(
      PersistedAttemptRecord(
        attemptId: completed.attemptId ?? const Uuid().v4(),
        challengeDate: completed.challengeDate,
        attemptNumber: completed.attemptNumber,
        idempotencyKey: completed.idempotencyKey ?? '',
        totalScore: completed.totalScore,
        totalDurationMs: completed.totalDurationMs,
        validationStatus: 'pending',
        results: completed.completedResults,
        startedAt: completed.startedAt,
        completedAt: DateTime.now().toUtc().toIso8601String(),
        isLocalPending: true,
      ),
    );

    // Enqueue durably into the sync queue for idempotent replay.
    if (completed.idempotencyKey != null && completed.idempotencyKey!.isNotEmpty) {
      await ref.read(syncQueueServiceProvider).enqueue(
        type: SyncOperationType.attemptSubmit,
        idempotencyKey: completed.idempotencyKey!,
        payload: {
          'attempt_id': completed.attemptId,
          'challenge_date': completed.challengeDate,
          'idempotency_key': completed.idempotencyKey,
          'client_reported_score': completed.totalScore,
          'started_at': completed.startedAt,
          'results': completed.completedResults
              .map((r) => {
                    'game_id': r.gameId,
                    'client_score': r.score,
                    'duration_ms': r.durationMs,
                    'evidence': r.evidence,
                  })
              .toList(growable: false),
        },
      );
      ref.invalidate(pendingSyncCountProvider);
    }

    await syncPendingAttempt();
  }

  /// Attempts to submit a completed challenge to `/api/v1/attempts/submit`.
  Future<void> syncPendingAttempt() async {
    final repo = ref.read(sessionRepositoryProvider);
    state = state.copyWith(
      phase: SessionPhase.syncPending,
      clearSyncError: true,
    );
    await repo.saveActiveSession(state);

    try {
      final serverRecord = await repo.submitAttemptRemote(state);
      final syncedState = state.copyWith(
        phase: SessionPhase.synced,
        validationStatus: serverRecord.validationStatus,
        clearSyncError: true,
      );
      state = syncedState;
      await repo.saveActiveSession(syncedState);
      ref.invalidate(todayLocalAttemptsProvider(state.challengeDate));
      ref.invalidate(attemptHistoryProvider);
    } on AppException catch (e) {
      final pendingState = state.copyWith(
        phase: SessionPhase.syncPending,
        syncError: e.message,
      );
      state = pendingState;
      await repo.saveActiveSession(pendingState);
    } catch (_) {
      final pendingState = state.copyWith(
        phase: SessionPhase.syncPending,
        syncError: 'Unable to sync right now. Saved locally.',
      );
      state = pendingState;
      await repo.saveActiveSession(pendingState);
    }
  }

  Future<void> clearSession() async {
    _countdownTimer?.cancel();
    state = const ChallengeSessionState();
    await ref.read(sessionRepositoryProvider).clearActiveSession();
  }
}

final challengeSessionProvider =
    NotifierProvider<ChallengeSessionController, ChallengeSessionState>(
  ChallengeSessionController.new,
);
