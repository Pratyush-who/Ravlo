import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_progress.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class GameResultScreen extends ConsumerWidget {
  const GameResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(challengeSessionProvider);
    final result = session.lastResult;
    final game = session.currentGame;
    final isLastGame = session.currentGameIndex >= session.games.length - 1;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'Game ${session.currentGameIndex + 1} Complete',
          style: theme.textTheme.titleMedium,
        ),
      ),
      body: DmPageContainer(
        maxWidth: 560,
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DmChallengeProgressBar(
                total: session.games.isEmpty ? 5 : session.games.length,
                completedCount: session.completedResults.length,
              ),
              const Spacer(),
              DmCard(
                padding: const EdgeInsets.all(DmSpacing.xxl),
                child: Column(
                  children: [
                    Text(
                      game?.name ?? 'Mini-Game',
                      style: theme.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: DmSpacing.xl),
                    DmScoreRing(
                      score: result?.score ?? 0,
                      maxScore: 20,
                      size: 132,
                    ),
                    const SizedBox(height: DmSpacing.xl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          result != null
                              ? '${(result.durationMs / 1000).toStringAsFixed(1)}s duration'
                              : 'No result recorded',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(),
              DmButton(
                label: isLastGame ? 'View Final Results' : 'Next Game',
                icon: isLastGame
                    ? Icons.check_rounded
                    : Icons.arrow_forward_rounded,
                expand: true,
                onPressed: () async {
                  await ref
                      .read(challengeSessionProvider.notifier)
                      .advanceAfterGameResult();
                  if (!context.mounted) return;
                  if (isLastGame) {
                    context.go('/session/results');
                  } else {
                    context.go('/session/instructions');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
