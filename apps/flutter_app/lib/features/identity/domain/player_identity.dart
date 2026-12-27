/// Represents an anonymous installation identity backed by a server-issued token.
class PlayerIdentity {
  const PlayerIdentity({
    required this.installationId,
    required this.platform,
    this.installationToken,
    this.displayName,
    this.syncedWithServer = false,
  });

  final String installationId;
  final String platform;
  final String? installationToken;
  final String? displayName;
  final bool syncedWithServer;

  String get effectiveLabel {
    final trimmed = displayName?.trim() ?? '';
    return trimmed.isEmpty ? 'Anonymous Mind' : trimmed;
  }

  PlayerIdentity copyWith({
    String? installationId,
    String? installationToken,
    String? displayName,
    bool clearDisplayName = false,
    bool? syncedWithServer,
  }) {
    return PlayerIdentity(
      installationId: installationId ?? this.installationId,
      platform: platform,
      installationToken: installationToken ?? this.installationToken,
      displayName: clearDisplayName ? null : (displayName ?? this.displayName),
      syncedWithServer: syncedWithServer ?? this.syncedWithServer,
    );
  }

  factory PlayerIdentity.fromServerJson(
    Map<String, dynamic> json, {
    String? token,
  }) {
    return PlayerIdentity(
      installationId: json['id'] as String,
      platform: json['platform'] as String? ?? 'unknown',
      installationToken: token,
      displayName: json['display_name'] as String?,
      syncedWithServer: true,
    );
  }
}
