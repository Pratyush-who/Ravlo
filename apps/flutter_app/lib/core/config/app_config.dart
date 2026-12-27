import 'package:flutter/foundation.dart';

/// Environment-based configuration supplied via `--dart-define`.
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.appEnv,
    required this.requestTimeout,
  });

  final String apiBaseUrl;
  final String appEnv;
  final Duration requestTimeout;

  static const _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _envName = String.fromEnvironment('APP_ENV', defaultValue: 'development');

  factory AppConfig.fromEnvironment() {
    final resolvedUrl = _envBaseUrl.isNotEmpty
        ? _envBaseUrl
        : _defaultBaseUrl();

    return AppConfig(
      apiBaseUrl: resolvedUrl,
      appEnv: _envName,
      requestTimeout: const Duration(seconds: 15),
    );
  }

  static String _defaultBaseUrl() {
    if (kIsWeb) {
      return 'http://localhost:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android emulator loopback to host machine.
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  String get platformName {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return 'unknown';
    }
  }
}
