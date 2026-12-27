import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  Future<String?> readString(String key) async =>
      _requirePrefs.getString('kv:$key');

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
  Future<String?> readCachedJson(String namespace, String cacheKey) async =>
      _requirePrefs.getString('cache:$namespace:$cacheKey');

  @override
  Future<void> clearCacheNamespace(String namespace) async {
    final prefix = 'cache:$namespace:';
    final keys = _requirePrefs
        .getKeys()
        .where((k) => k.startsWith(prefix))
        .toList(growable: false);
    for (final k in keys) {
      await _requirePrefs.remove(k);
    }
  }

  @override
  Future<void> clearAll() async {
    await _requirePrefs.clear();
  }
}
