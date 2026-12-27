import 'package:daily_mind/core/config/app_config.dart';
import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:daily_mind/features/identity/domain/player_identity.dart';
import 'package:uuid/uuid.dart';

class IdentityRepository {
  IdentityRepository({
    required this._localStore,
    required this._apiClient,
    required this._config,
  });

  final LocalStore _localStore;
  final ApiClient _apiClient;
  final AppConfig _config;

  static const _kInstallationIdKey = 'identity.installation_id';
  static const _kTokenKey = 'identity.installation_token';
  static const _kDisplayNameKey = 'identity.display_name';

  Future<PlayerIdentity> loadLocalIdentity() async {
    var installationId = await _localStore.readString(_kInstallationIdKey);
    if (installationId == null || installationId.isEmpty) {
      installationId = const Uuid().v4();
      await _localStore.writeString(_kInstallationIdKey, installationId);
    }

    final token = await _localStore.readString(_kTokenKey);
    final displayName = await _localStore.readString(_kDisplayNameKey);

    return PlayerIdentity(
      installationId: installationId,
      platform: _config.platformName,
      installationToken: token,
      displayName: displayName,
      syncedWithServer: false,
    );
  }

  /// Registers a new installation if no server token exists, or verifies `/me`.
  Future<PlayerIdentity> syncWithServer(PlayerIdentity local) async {
    if (local.installationToken != null &&
        local.installationToken!.isNotEmpty) {
      final data = await _apiClient.get('/api/v1/installations/me');
      final remote = PlayerIdentity.fromServerJson(
        data,
        token: local.installationToken,
      );
      await _persist(remote);
      return remote;
    }

    final data = await _apiClient.post(
      '/api/v1/installations',
      data: {
        'platform': local.platform,
        'app_version': '1.0.0',
        if (local.displayName != null && local.displayName!.isNotEmpty)
          'display_name': local.displayName,
      },
    );

    final instJson = data['installation'] as Map<String, dynamic>;
    final token = data['installation_token'] as String;
    final remote = PlayerIdentity.fromServerJson(instJson, token: token);
    await _persist(remote);
    return remote;
  }

  Future<PlayerIdentity> updateDisplayName(
    PlayerIdentity current,
    String? rawName,
  ) async {
    final trimmed = rawName?.trim();
    final normalized = (trimmed == null || trimmed.isEmpty) ? null : trimmed;

    final data = await _apiClient.patch(
      '/api/v1/installations/me/display-name',
      data: {'display_name': normalized},
    );

    final updated = PlayerIdentity.fromServerJson(
      data,
      token: current.installationToken,
    );
    await _persist(updated);
    return updated;
  }

  Future<void> _persist(PlayerIdentity identity) async {
    await _localStore.writeString(_kInstallationIdKey, identity.installationId);
    if (identity.installationToken != null) {
      await _localStore.writeString(_kTokenKey, identity.installationToken!);
    }
    if (identity.displayName == null) {
      await _localStore.remove(_kDisplayNameKey);
    } else {
      await _localStore.writeString(_kDisplayNameKey, identity.displayName!);
    }
  }
}
