import 'dart:convert';
import 'dart:math' as math;

import 'package:daily_mind/core/errors/app_exception.dart';
import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/core/sync/sync_operation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Durable offline synchronization queue persisted in [LocalStore].
///
/// Uses exponential backoff with random jitter and idempotency keys.
/// Never assumes background OS execution — flushes on startup, enqueue,
/// manual retry, and app foreground resume.
class SyncQueueService {
  SyncQueueService({
    required this._localStore,
    required this._apiClient,
    required this._hasToken,
  });

  final LocalStore _localStore;
  final ApiClient _apiClient;
  final bool Function() _hasToken;

  static const _kQueueKey = 'sync.queue.v1';
  static const _baseDelay = Duration(seconds: 2);
  static const _maxDelay = Duration(minutes: 5);
  final _rng = math.Random();
  bool _flushing = false;

  Future<List<SyncOperation>> loadAll() async {
    final raw = await _localStore.readString(_kQueueKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SyncOperation.fromJson)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveAll(List<SyncOperation> ops) async {
    await _localStore.writeString(
      _kQueueKey,
      jsonEncode(ops.map((o) => o.toJson()).toList(growable: false)),
    );
  }

  Future<int> pendingCount() async {
    final all = await loadAll();
    return all.where((o) => o.status == SyncOperationStatus.pending).length;
  }

  /// Enqueues an operation idempotently (skips if `idempotencyKey` already exists).
  Future<SyncOperation> enqueue({
    required SyncOperationType type,
    required String idempotencyKey,
    required Map<String, dynamic> payload,
  }) async {
    final all = [...await loadAll()];
    for (final existing in all) {
      if (existing.idempotencyKey == idempotencyKey) {
        return existing;
      }
    }

    final op = SyncOperation(
      operationId: const Uuid().v4(),
      idempotencyKey: idempotencyKey,
      type: type,
      payload: payload,
      createdAtUtc: DateTime.now().toUtc(),
    );
    all.add(op);
    await _saveAll(all);
    return op;
  }

  /// Processes all due pending operations sequentially.
  Future<void> flushDue({bool ignoreBackoff = false}) async {
    if (_flushing || !_hasToken()) return;
    _flushing = true;
    try {
      final ops = [...await loadAll()];
      final now = DateTime.now().toUtc();
      var changed = false;

      for (var i = 0; i < ops.length; i++) {
        final op = ops[i];
        if (op.status != SyncOperationStatus.pending) continue;
        if (!ignoreBackoff && !op.isDue(now)) continue;

        try {
          await _dispatch(op);
          ops[i] = op.copyWith(
            status: SyncOperationStatus.synced,
            clearNextRetry: true,
            clearError: true,
          );
          changed = true;
        } on AppException catch (e) {
          changed = true;
          // 4xx validation/expired/conflict errors are non-retryable rejections.
          final status = e.statusCode ?? 0;
          if (status >= 400 && status < 500 && status != 408 && status != 429) {
            ops[i] = op.copyWith(
              status: SyncOperationStatus.rejected,
              lastError: e.message,
              clearNextRetry: true,
            );
          } else {
            ops[i] = _scheduleRetry(op, now, e.message);
          }
        } catch (e) {
          changed = true;
          ops[i] = _scheduleRetry(op, now, e.toString());
        }
      }

      if (changed) {
        // Retain pending, rejected, and the 20 most recent synced operations.
        final active = ops
            .where((o) => o.status != SyncOperationStatus.synced)
            .toList();
        final synced = ops
            .where((o) => o.status == SyncOperationStatus.synced)
            .toList();
        final trimmedSynced =
            synced.length > 20 ? synced.sublist(synced.length - 20) : synced;
        await _saveAll([...active, ...trimmedSynced]);
      }
    } finally {
      _flushing = false;
    }
  }

  Future<void> _dispatch(SyncOperation op) async {
    switch (op.type) {
      case SyncOperationType.attemptSubmit:
        await _apiClient.post('/api/v1/attempts/submit', data: op.payload);
      case SyncOperationType.displayNameUpdate:
        await _apiClient.patch(
          '/api/v1/installations/me/display-name',
          data: op.payload,
        );
      case SyncOperationType.analyticsEvent:
        await _apiClient.post(
          '/api/v1/analytics/events/batch',
          data: {
            'events': [
              {
                'event_id': op.operationId,
                ...op.payload,
                'occurred_at': op.createdAtUtc.toUtc().toIso8601String(),
              },
            ],
          },
        );
    }
  }

  SyncOperation _scheduleRetry(SyncOperation op, DateTime now, String err) {
    final nextRetry = op.retryCount + 1;
    final expMs = _baseDelay.inMilliseconds * math.pow(2, nextRetry.clamp(0, 8));
    final cappedMs = math.min(expMs, _maxDelay.inMilliseconds.toDouble());
    // Apply ±25% random jitter to prevent thundering herds.
    final jitterFactor = 0.75 + _rng.nextDouble() * 0.5;
    final delayMs = (cappedMs * jitterFactor).round();

    return op.copyWith(
      retryCount: nextRetry,
      nextRetryAtUtc: now.add(Duration(milliseconds: delayMs)),
      lastError: err,
    );
  }
}

final syncQueueServiceProvider = Provider<SyncQueueService>((ref) {
  return SyncQueueService(
    localStore: ref.watch(localStoreProvider),
    apiClient: ref.watch(apiClientProvider),
    hasToken: () {
      final token = ref.read(installationTokenHolderProvider);
      return token != null && token.isNotEmpty;
    },
  );
});

final pendingSyncCountProvider = FutureProvider<int>((ref) async {
  return ref.watch(syncQueueServiceProvider).pendingCount();
});
