enum SyncOperationType {
  attemptSubmit,
  displayNameUpdate,
  analyticsEvent,
}

enum SyncOperationStatus {
  pending,
  synced,
  rejected,
}

class SyncOperation {
  const SyncOperation({
    required this.operationId,
    required this.idempotencyKey,
    required this.type,
    required this.payload,
    required this.createdAtUtc,
    this.status = SyncOperationStatus.pending,
    this.retryCount = 0,
    this.nextRetryAtUtc,
    this.lastError,
  });

  final String operationId;
  final String idempotencyKey;
  final SyncOperationType type;
  final Map<String, dynamic> payload;
  final DateTime createdAtUtc;
  final SyncOperationStatus status;
  final int retryCount;
  final DateTime? nextRetryAtUtc;
  final String? lastError;

  bool isDue(DateTime nowUtc) {
    if (status != SyncOperationStatus.pending) return false;
    if (nextRetryAtUtc == null) return true;
    return !nowUtc.isBefore(nextRetryAtUtc!);
  }

  SyncOperation copyWith({
    SyncOperationStatus? status,
    int? retryCount,
    DateTime? nextRetryAtUtc,
    bool clearNextRetry = false,
    String? lastError,
    bool clearError = false,
  }) {
    return SyncOperation(
      operationId: operationId,
      idempotencyKey: idempotencyKey,
      type: type,
      payload: payload,
      createdAtUtc: createdAtUtc,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      nextRetryAtUtc:
          clearNextRetry ? null : (nextRetryAtUtc ?? this.nextRetryAtUtc),
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toJson() => {
        'operation_id': operationId,
        'idempotency_key': idempotencyKey,
        'type': type.name,
        'payload': payload,
        'created_at_utc': createdAtUtc.toUtc().toIso8601String(),
        'status': status.name,
        'retry_count': retryCount,
        'next_retry_at_utc': nextRetryAtUtc?.toUtc().toIso8601String(),
        'last_error': lastError,
      };

  factory SyncOperation.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'analyticsEvent';
    final statusName = json['status'] as String? ?? 'pending';
    final nextRaw = json['next_retry_at_utc'] as String?;

    return SyncOperation(
      operationId: json['operation_id'] as String,
      idempotencyKey: json['idempotency_key'] as String? ?? '',
      type: SyncOperationType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => SyncOperationType.analyticsEvent,
      ),
      payload: json['payload'] is Map<String, dynamic>
          ? json['payload'] as Map<String, dynamic>
          : const {},
      createdAtUtc: DateTime.tryParse(json['created_at_utc'] as String? ?? '')
              ?.toUtc() ??
          DateTime.now().toUtc(),
      status: SyncOperationStatus.values.firstWhere(
        (s) => s.name == statusName,
        orElse: () => SyncOperationStatus.pending,
      ),
      retryCount: (json['retry_count'] as num?)?.toInt() ?? 0,
      nextRetryAtUtc:
          nextRaw != null ? DateTime.tryParse(nextRaw)?.toUtc() : null,
      lastError: json['last_error'] as String?,
    );
  }
}
