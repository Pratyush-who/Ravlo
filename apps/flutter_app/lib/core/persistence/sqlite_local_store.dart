import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class SqliteLocalStore implements LocalStore {
  Database? _db;

  static const _dbName = 'daily_mind.db';
  static const _dbVersion = 1;

  @override
  Future<void> init() async {
    if (_db != null) return;

    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, _dbName);

    _db = await openDatabase(
      dbPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE kv_store (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE json_cache (
            namespace TEXT NOT NULL,
            cache_key TEXT NOT NULL,
            payload TEXT NOT NULL,
            updated_at INTEGER NOT NULL,
            PRIMARY KEY (namespace, cache_key)
          )
        ''');
      },
    );
  }

  Database get _requireDb {
    final db = _db;
    if (db == null) {
      throw StateError('SqliteLocalStore.init() must be called before use.');
    }
    return db;
  }

  @override
  Future<String?> readString(String key) async {
    final rows = await _requireDb.query(
      'kv_store',
      columns: const ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  @override
  Future<void> writeString(String key, String value) async {
    await _requireDb.insert(
      'kv_store',
      {
        'key': key,
        'value': value,
        'updated_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> remove(String key) async {
    await _requireDb.delete('kv_store', where: 'key = ?', whereArgs: [key]);
  }

  @override
  Future<void> cacheJson(
    String namespace,
    String cacheKey,
    String jsonPayload,
  ) async {
    await _requireDb.insert(
      'json_cache',
      {
        'namespace': namespace,
        'cache_key': cacheKey,
        'payload': jsonPayload,
        'updated_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<String?> readCachedJson(String namespace, String cacheKey) async {
    final rows = await _requireDb.query(
      'json_cache',
      columns: const ['payload'],
      where: 'namespace = ? AND cache_key = ?',
      whereArgs: [namespace, cacheKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['payload'] as String?;
  }

  @override
  Future<void> clearCacheNamespace(String namespace) async {
    await _requireDb.delete(
      'json_cache',
      where: 'namespace = ?',
      whereArgs: [namespace],
    );
  }

  @override
  Future<void> clearAll() async {
    await _requireDb.delete('kv_store');
    await _requireDb.delete('json_cache');
  }
}
