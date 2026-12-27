import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_progress.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/session/domain/session_state.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class GamePlayScreen extends ConsumerWidget {
  const GamePlayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(challengeSessionProvider);
    final registry = ref.watch(gameHostRegistryProvider);
    final soundEnabled = ref.watch(soundEnabledProvider);
    final game = session.currentGame;
    final theme = Theme.of(context);

    if (game == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Game')),
        body: Center(
          child: DmButton(
            label: 'Back to Home',
            onPressed: () => context.go('/today'),
          ),
        ),
      );
    }

    final engineBuilder = registry.builderFor(game.slug);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Pause and return home',
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/today'),
        ),
        title: Text(
          '${session.currentGameIndex + 1} / ${session.games.length}  ·  ${game.name}',
          style: theme.textTheme.titleMedium,
        ),
        actions: [
          IconButton(
            tooltip: soundEnabled ? 'Mute sound' : 'Unmute sound',
            icon: Icon(
              soundEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
              size: 20,
            ),
            onPressed: () =>
                ref.read(soundEnabledProvider.notifier).toggle(!soundEnabled),
          ),
          const SizedBox(width: DmSpacing.xs),
        ],
      ),
      body: DmPageContainer(
        maxWidth: 680,
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DmChallengeProgressBar(
                total: session.games.length,
                completedCount: session.completedResults.length,
                activeIndex: session.currentGameIndex,
              ),
              const SizedBox(height: DmSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  DmStatusBadge(
                    label: session.phase == SessionPhase.countdown
                        ? 'COUNTDOWN'
                        : 'PLAYING',
                    tone: DmBadgeTone.accent,
                  ),
                  Text(
                    'Attempt #${session.attemptNumber}  ·  ${game.maxScore} pts',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: DmSpacing.lg),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 520),
                    child: DmGameCanvas(
                      aspectRatio: 1,
                      child: session.phase == SessionPhase.countdown
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${session.countdownSeconds}',
                                    style: const TextStyle(
                                      fontSize: 64,
                                      fontWeight: FontWeight.w700,
                                      color: DmColors.accentBright,
                                    ),
                                  ),
                                  const SizedBox(height: DmSpacing.sm),
                                  Text(
                                    'Get ready',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            )
                          : (engineBuilder != null
                              ? engineBuilder(
                                  context,
                                  game,
                                  game.gameSeed,
                                  soundEnabled,
                                  (payload) async {
                                    await ref
                                        .read(challengeSessionProvider.notifier)
                                        .completeCurrentGame(payload);
                                    if (context.mounted) {
                                      context.go('/session/game-result');
                                    }
                                  },
                                )
                              : Padding(
                                  padding: const EdgeInsets.all(DmSpacing.xxl),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.widgets_outlined,
                                        size: 32,
                                        color: DmColors.textMuted,
                                      ),
                                      const SizedBox(height: DmSpacing.md),
                                      Text(
                                        'Game Host Ready',
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: DmSpacing.xs),
                                      Text(
                                        'Engine "${game.slug}" is not registered yet. Mechanics can be plugged into GameHostRegistry without modifying this flow.',
                                        style: theme.textTheme.bodySmall,
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                )),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: DmSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: DmButton(
                      label: 'Instructions',
                      variant: DmButtonVariant.secondary,
                      onPressed: () => context.pop(),
                    ),
                  ),
                  const SizedBox(width: DmSpacing.md),
                  Expanded(
                    child: DmButton(
                      label: 'Save & Exit',
                      variant: DmButtonVariant.ghost,
                      onPressed: () => context.go('/today'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
