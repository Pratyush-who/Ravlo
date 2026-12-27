/// Represents an anonymous installation identity (no login/auth).
class PlayerIdentity {
  const PlayerIdentity({
    required this.installationId,
    required this.platform,
    this.playerId,
    this.displayName,
    this.syncedWithServer = false,
  });

  final String installationId;
  final String platform;
  final String? playerId;
  final String? displayName;
  final bool syncedWithServer;

  String get effectiveLabel {
    final trimmed = displayName?.trim() ?? '';
    return trimmed.isEmpty ? 'Anonymous Mind' : trimmed;
  }

  PlayerIdentity copyWith({
    String? playerId,
    String? displayName,
    bool clearDisplayName = false,
    bool? syncedWithServer,
  }) {
    return PlayerIdentity(
      installationId: installationId,
      platform: platform,
      playerId: playerId ?? this.playerId,
      displayName: clearDisplayName ? null : (displayName ?? this.displayName),
      syncedWithServer: syncedWithServer ?? this.syncedWithServer,
    );
  }

  factory PlayerIdentity.fromServerJson(Map<String, dynamic> json) {
    return PlayerIdentity(
      installationId: json['installation_id'] as String,
      platform: json['platform'] as String? ?? 'unknown',
      playerId: json['id'] as String?,
      displayName: json['display_name'] as String?,
      syncedWithServer: true,
    );
  }
}
