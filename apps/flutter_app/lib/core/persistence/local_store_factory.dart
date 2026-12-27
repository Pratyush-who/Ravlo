import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:daily_mind/core/persistence/sqlite_local_store.dart';
import 'package:daily_mind/core/persistence/web_local_store.dart';
import 'package:flutter/foundation.dart';

/// Creates the platform-appropriate [LocalStore] implementation.
LocalStore createLocalStore() {
  if (kIsWeb) {
    return WebLocalStore();
  }
  return SqliteLocalStore();
}
