import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Web persistence adapter implementing [LocalStore] using browser storage.
class WebLocalStore implements LocalStore {
  SharedPreferences? _prefs;

  @override
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  SharedPreferences get _requirePrefs {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError('WebLocalStore.init() must be called before use.');
    }
    return prefs;
  }

  @override
  Future<String?> readString(String key) async {
    return _requirePrefs.getString('kv:$key');
  }

  @override
  Future<void> writeString(String key, String value) async {
    await _requirePrefs.setString('kv:$key', value);
  }

  @override
  Future<void> remove(String key) async {
    await _requirePrefs.remove('kv:$key');
  }

  @override
  Future<void> cacheJson(
    String namespace,
    String cacheKey,
    String jsonPayload,
  ) async {
    await _requirePrefs.setString('cache:$namespace:$cacheKey', jsonPayload);
  }

  @override
  Future<String?> readCachedJson(String namespace, String cacheKey) async {
    return _requirePrefs.getString('cache:$namespace:$cacheKey');
  }
}
