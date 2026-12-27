import 'package:daily_mind/app/daily_mind_app.dart';
import 'package:daily_mind/core/config/app_config.dart';
import 'package:daily_mind/core/persistence/local_store_factory.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = AppConfig.fromEnvironment();
  final localStore = createLocalStore();
  await localStore.init();

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        localStoreProvider.overrideWithValue(localStore),
      ],
      child: const DailyMindApp(),
    ),
  );
}
