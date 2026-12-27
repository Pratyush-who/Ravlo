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
  static const _kDisplayNameKey = 'identity.display_name';
  static const _kPlayerIdKey = 'identity.player_id';

  /// Loads or generates the local anonymous installation ID.
  Future<PlayerIdentity> loadLocalIdentity() async {
    var installationId = await _localStore.readString(_kInstallationIdKey);
    if (installationId == null || installationId.isEmpty) {
      installationId = const Uuid().v4();
      await _localStore.writeString(_kInstallationIdKey, installationId);
    }

    final displayName = await _localStore.readString(_kDisplayNameKey);
    final playerId = await _localStore.readString(_kPlayerIdKey);

    return PlayerIdentity(
      installationId: installationId,
      platform: _config.platformName,
      playerId: playerId,
      displayName: displayName,
      syncedWithServer: false,
    );
  }

  /// Registers or touches the anonymous installation identity on the backend.
  Future<PlayerIdentity> registerRemote(PlayerIdentity local) async {
    final data = await _apiClient.post(
      '/v1/identity/register',
      data: {
        'installation_id': local.installationId,
        'platform': local.platform,
      },
    );

    final remote = PlayerIdentity.fromServerJson(data);
    if (remote.playerId != null) {
      await _localStore.writeString(_kPlayerIdKey, remote.playerId!);
    }
    if (remote.displayName != null) {
      await _localStore.writeString(_kDisplayNameKey, remote.displayName!);
    }
    return remote;
  }

  /// Updates the optional display name on the backend and caches it locally.
  Future<PlayerIdentity> updateDisplayName(
    PlayerIdentity current,
    String? rawName,
  ) async {
    final trimmed = rawName?.trim();
    final normalized = (trimmed == null || trimmed.isEmpty) ? null : trimmed;

    final data = await _apiClient.patch(
      '/v1/identity/me/display-name',
      data: {'display_name': normalized},
    );

    final updated = PlayerIdentity.fromServerJson(data);
    if (updated.displayName == null) {
      await _localStore.remove(_kDisplayNameKey);
    } else {
      await _localStore.writeString(_kDisplayNameKey, updated.displayName!);
    }
    return updated;
  }
}
