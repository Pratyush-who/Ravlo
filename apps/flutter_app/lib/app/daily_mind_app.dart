import 'package:daily_mind/app/router.dart';
import 'package:daily_mind/core/design_system/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DailyMindApp extends ConsumerWidget {
  const DailyMindApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Daily Mind',
      debugShowCheckedModeBanner: false,
      theme: DmTheme.dark(),
      routerConfig: router,
    );
  }
}
