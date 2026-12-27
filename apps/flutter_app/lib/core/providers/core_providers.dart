import 'package:daily_mind/core/config/app_config.dart';
import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

final localStoreProvider = Provider<LocalStore>((ref) {
  throw UnimplementedError('localStoreProvider must be overridden in main().');
});

class InstallationTokenNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setToken(String? token) {
    state = token;
  }
}

final installationTokenHolderProvider =
    NotifierProvider<InstallationTokenNotifier, String?>(
  InstallationTokenNotifier.new,
);

class SoundEnabledNotifier extends Notifier<bool> {
  static const _kSoundKey = 'settings.sound_enabled';

  @override
  bool build() {
    _load();
    return true;
  }

  Future<void> _load() async {
    final raw = await ref.read(localStoreProvider).readString(_kSoundKey);
    if (raw != null) {
      state = raw == 'true';
    }
  }

  Future<void> toggle(bool value) async {
    state = value;
    await ref
        .read(localStoreProvider)
        .writeString(_kSoundKey, value ? 'true' : 'false');
  }
}

final soundEnabledProvider =
    NotifierProvider<SoundEnabledNotifier, bool>(SoundEnabledNotifier.new);

class IntroSeenNotifier extends Notifier<bool> {
  static const _kIntroKey = 'settings.intro_seen';

  @override
  bool build() => false;

  Future<bool> load() async {
    final raw = await ref.read(localStoreProvider).readString(_kIntroKey);
    final seen = raw == 'true';
    state = seen;
    return seen;
  }

  Future<void> markSeen() async {
    state = true;
    await ref.read(localStoreProvider).writeString(_kIntroKey, 'true');
  }

  Future<void> reset() async {
    state = false;
    await ref.read(localStoreProvider).remove(_kIntroKey);
  }
}

final introSeenProvider =
    NotifierProvider<IntroSeenNotifier, bool>(IntroSeenNotifier.new);

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  return ApiClient(
    config: config,
    installationTokenProvider: () => ref.read(installationTokenHolderProvider),
  );
});
