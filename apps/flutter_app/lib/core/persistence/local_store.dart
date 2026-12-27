/// Abstract offline persistence contract for Daily Mind.
///
/// Backed by SQLite (`sqflite`) on Android/iOS and `SharedPreferences` on Web.
abstract class LocalStore {
  Future<void> init();

  Future<String?> readString(String key);

  Future<void> writeString(String key, String value);

  Future<void> remove(String key);

  Future<void> cacheJson(String namespace, String cacheKey, String jsonPayload);

  Future<String?> readCachedJson(String namespace, String cacheKey);

  Future<void> clearCacheNamespace(String namespace);

  Future<void> clearAll();
}
