import 'package:daily_mind/app/router.dart';
import 'package:daily_mind/core/design_system/app_theme.dart';
import 'package:daily_mind/core/sync/sync_queue_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DailyMindApp extends ConsumerStatefulWidget {
  const DailyMindApp({super.key});

  @override
  ConsumerState<DailyMindApp> createState() => _DailyMindAppState();
}

class _DailyMindAppState extends ConsumerState<DailyMindApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(syncQueueServiceProvider).flushDue();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Sync only while active/resumed — never assume background OS execution.
    if (state == AppLifecycleState.resumed) {
      ref.read(syncQueueServiceProvider).flushDue();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Daily Mind',
      debugShowCheckedModeBanner: false,
      theme: DmTheme.dark(),
      routerConfig: router,
    );
  }
}
