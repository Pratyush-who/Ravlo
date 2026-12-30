import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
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
    final isSingleQuickPlay = session.games.length == 1 && session.isPractice;
    final isLastGame = session.currentGameIndex >= session.games.length - 1;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          isSingleQuickPlay
              ? (game?.name ?? 'Result')
              : 'Game ${session.currentGameIndex + 1} of ${session.games.length}',
          style: theme.textTheme.titleMedium,
        ),
      ),
      body: DmPageContainer(
        maxWidth: 520,
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isSingleQuickPlay)
                DmChallengeProgressBar(
                  total: session.games.isEmpty ? 5 : session.games.length,
                  completedCount: session.completedResults.length,
                ),
              const Spacer(),
              Column(
                children: [
                  Text(
                    game?.name ?? 'Result',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: DmSpacing.xl),
                  DmScoreRing(
                    score: result?.score ?? 0,
                    maxScore: 20,
                    size: 136,
                  ),
                  const SizedBox(height: DmSpacing.lg),
                  Text(
                    result != null
                        ? '${(result.durationMs / 1000).toStringAsFixed(1)}s'
                        : '—',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
              const Spacer(),
              if (isSingleQuickPlay) ...[
                DmButton(
                  label: 'Play Again',
                  expand: true,
                  onPressed: () {
                    if (game == null) return;
                    ref
                        .read(challengeSessionProvider.notifier)
                        .startSingleGamePractice(game);
                    context.go('/session/instructions');
                  },
                ),
                const SizedBox(height: DmSpacing.sm),
                DmButton(
                  label: 'Back Home',
                  variant: DmButtonVariant.secondary,
                  expand: true,
                  onPressed: () => context.go('/today'),
                ),
              ] else
                DmButton(
                  label: isLastGame ? 'See Final Score' : 'Next Game',
                  expand: true,
                  onPressed: () async {
                    await ref
                        .read(challengeSessionProvider.notifier)
                        .advanceAfterGameResult();
                    if (!context.mounted) return;
                    context.go(
                      isLastGame ? '/session/results' : '/session/instructions',
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
