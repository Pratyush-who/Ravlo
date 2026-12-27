import 'package:daily_mind/core/errors/app_exception.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/identity/data/identity_repository.dart';
import 'package:daily_mind/features/identity/domain/player_identity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final identityRepositoryProvider = Provider<IdentityRepository>((ref) {
  return IdentityRepository(
    localStore: ref.watch(localStoreProvider),
    apiClient: ref.watch(apiClientProvider),
    config: ref.watch(appConfigProvider),
  );
});

class IdentityController extends AsyncNotifier<PlayerIdentity> {
  @override
  Future<PlayerIdentity> build() async {
    final repo = ref.watch(identityRepositoryProvider);
    final local = await repo.loadLocalIdentity();
    ref
        .read(installationTokenHolderProvider.notifier)
        .setToken(local.installationToken);

    try {
      final remote = await repo.syncWithServer(local);
      ref
          .read(installationTokenHolderProvider.notifier)
          .setToken(remote.installationToken);
      return remote;
    } on AppException {
      return local;
    }
  }

  Future<void> syncWithServer() async {
    final current = state.asData?.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(identityRepositoryProvider);
      final remote = await repo.syncWithServer(current);
      ref
          .read(installationTokenHolderProvider.notifier)
          .setToken(remote.installationToken);
      return remote;
    });
  }

  Future<void> updateDisplayName(String? displayName) async {
    final current = state.asData?.value;
    if (current == null) return;
    final repo = ref.read(identityRepositoryProvider);
    final updated = await repo.updateDisplayName(current, displayName);
    state = AsyncData(updated);
  }
}

final identityControllerProvider =
    AsyncNotifierProvider<IdentityController, PlayerIdentity>(
  IdentityController.new,
);
