import 'dart:async';

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/core/sync/sync_operation.dart';
import 'package:daily_mind/core/sync/sync_queue_service.dart';
import 'package:daily_mind/features/identity/presentation/identity_providers.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

/// Instant local-only bootstrap. Never waits for the backend before opening the app.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    final introSeen = await ref.read(introSeenProvider.notifier).load();
    await ref.read(challengeSessionProvider.notifier).restore();

    // Kick off local identity load without blocking on any HTTP request.
    unawaited(ref.read(identityControllerProvider.future));

    final refParam = Uri.base.queryParameters['ref'];
    final challengeParam = Uri.base.queryParameters['challenge'];
    if (refParam == 'share' ||
        (challengeParam != null && challengeParam.isNotEmpty)) {
      unawaited(
        ref.read(syncQueueServiceProvider).enqueue(
          type: SyncOperationType.analyticsEvent,
          idempotencyKey: 'landing-${const Uuid().v4()}',
          payload: {
            'event_name': 'public_landing_visit',
            'properties': {
              'ref': refParam ?? 'direct',
              'challenge_date': ?challengeParam,
            },
          },
        ),
      );
    }

    if (!mounted) return;
    context.go(introSeen ? '/today' : '/intro');
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: DmColors.bg,
      body: Center(
        child: Text(
          'Daily Mind',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: DmColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
