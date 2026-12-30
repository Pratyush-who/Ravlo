import 'package:flutter/foundation.dart';

/// Environment-based configuration supplied via `--dart-define`.
/// Never embed backend secrets in the Flutter client bundle.
class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.publicWebUrl,
    required this.appEnv,
    required this.requestTimeout,
  });

  final String apiBaseUrl;
  final String publicWebUrl;
  final String appEnv;
  final Duration requestTimeout;

  static const _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _envPublicWebUrl = String.fromEnvironment(
    'PUBLIC_WEB_URL',
    defaultValue: 'https://dailymind.app',
  );
  static const _envName =
      String.fromEnvironment('APP_ENV', defaultValue: 'development');

  factory AppConfig.fromEnvironment() {
    return AppConfig(
      apiBaseUrl: _envBaseUrl.isNotEmpty ? _envBaseUrl : _defaultBaseUrl(),
      publicWebUrl: _envPublicWebUrl,
      appEnv: _envName,
      // Fast timeout so offline / down servers never stall the app on spinners.
      requestTimeout: const Duration(seconds: 4),
    );
  }

  static String _defaultBaseUrl() {
    if (kIsWeb) {
      return 'http://localhost:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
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
