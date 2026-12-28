import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Securely stores the anonymous installation token using platform keystores
/// (Keychain on iOS, EncryptedSharedPreferences/Keystore on Android), falling
/// back to [LocalStore] on Web where native keystores are unavailable.
class TokenVault {
  TokenVault({required this._fallbackStore})
      : _secure = kIsWeb ? null : const FlutterSecureStorage();

  final LocalStore _fallbackStore;
  final FlutterSecureStorage? _secure;

  static const _kTokenKey = 'identity.installation_token';

  Future<String?> readToken() async {
    final secure = _secure;
    if (secure != null) {
      try {
        final v = await secure.read(key: _kTokenKey);
        if (v != null && v.isNotEmpty) return v;
      } catch (_) {
        // Fallback to LocalStore if platform keystore read fails.
      }
    }
    return _fallbackStore.readString(_kTokenKey);
  }

  Future<void> writeToken(String token) async {
    final secure = _secure;
    if (secure != null) {
      try {
        await secure.write(key: _kTokenKey, value: token);
        return;
      } catch (_) {
        // Fallback to LocalStore if platform keystore write fails.
      }
    }
    await _fallbackStore.writeString(_kTokenKey, token);
  }

  Future<void> deleteToken() async {
    final secure = _secure;
    if (secure != null) {
      try {
        await secure.delete(key: _kTokenKey);
      } catch (_) {}
    }
    await _fallbackStore.remove(_kTokenKey);
  }
}
