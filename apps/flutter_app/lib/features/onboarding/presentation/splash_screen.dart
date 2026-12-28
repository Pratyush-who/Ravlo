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
    final introSeenFuture = ref.read(introSeenProvider.notifier).load();
    final restoreFuture = ref.read(challengeSessionProvider.notifier).restore();

    // Track public landing-link visits with challenge attribution separately from shares.
    final refParam = Uri.base.queryParameters['ref'];
    final challengeParam = Uri.base.queryParameters['challenge'];
    if (refParam == 'share' || (challengeParam != null && challengeParam.isNotEmpty)) {
      await ref.read(syncQueueServiceProvider).enqueue(
        type: SyncOperationType.analyticsEvent,
        idempotencyKey: 'landing-${const Uuid().v4()}',
        payload: {
          'event_name': 'public_landing_visit',
          'properties': {
            'ref': refParam ?? 'direct',
            'challenge_date': ?challengeParam,
          },
        },
      );
    }

    // Wait for local identity + best-effort backend registration.
    try {
      await ref.read(identityControllerProvider.future);
    } catch (_) {
      // Offline initialization continues gracefully.
    }

    await Future.wait([
      introSeenFuture,
      restoreFuture,
      Future<void>.delayed(const Duration(milliseconds: 550)),
    ]);

    if (!mounted) return;
    final introSeen = await introSeenFuture;
    if (!mounted) return;

    if (introSeen) {
      context.go('/today');
    } else {
      context.go('/intro');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DmColors.bg,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: DmColors.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: DmColors.accent.withValues(alpha: 0.45),
                  width: 1.25,
                ),
              ),
              child: const Icon(
                Icons.blur_circular_rounded,
                color: DmColors.accentBright,
                size: 30,
              ),
            ),
            const SizedBox(height: DmSpacing.lg),
            Text(
              'Daily Mind',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: DmSpacing.xs),
            Text(
              'Five daily tests of perception',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: DmSpacing.xxl),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: DmColors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
