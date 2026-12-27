import 'package:daily_mind/core/config/app_config.dart';
import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Environment configuration injected at app startup.
final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

/// Overridden at app startup after [LocalStore.init] finishes.
final localStoreProvider = Provider<LocalStore>((ref) {
  throw UnimplementedError('localStoreProvider must be overridden in main().');
});

class InstallationIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setId(String? id) {
    state = id;
  }
}

/// Holds the active anonymous installation ID once loaded from [LocalStore].
final installationIdHolderProvider =
    NotifierProvider<InstallationIdNotifier, String?>(
  InstallationIdNotifier.new,
);

/// Centralized API client injected with base URL and installation identity header.
final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  return ApiClient(
    config: config,
    installationIdProvider: () => ref.read(installationIdHolderProvider),
  );
});
