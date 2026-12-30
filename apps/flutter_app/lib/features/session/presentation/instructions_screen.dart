import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_progress.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class InstructionsScreen extends ConsumerWidget {
  const InstructionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(challengeSessionProvider);
    final game = session.currentGame;
    final theme = Theme.of(context);

    if (game == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pre-Game')),
        body: Center(
          child: DmButton(
            label: 'Back to Home',
            onPressed: () => context.go('/today'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/today'),
        ),
        title: Text(
          session.games.length == 1
              ? 'Quick Play'
              : 'Game ${session.currentGameIndex + 1} of ${session.games.length}',
          style: theme.textTheme.titleMedium,
        ),
      ),
      body: DmPageContainer(
        maxWidth: 600,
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
              const Spacer(),
              DmCard(
                padding: const EdgeInsets.all(DmSpacing.xxl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        DmStatusBadge(
                          label: game.category.toUpperCase(),
                          tone: DmBadgeTone.accent,
                        ),
                        const SizedBox(width: DmSpacing.sm),
                        DmStatusBadge(
                          label: '${game.maxScore} PTS MAX',
                          tone: DmBadgeTone.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: DmSpacing.xl),
                    Text(
                      game.name,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: DmSpacing.md),
                    Text(
                      game.description,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: DmColors.textSecondary,
                      ),
                    ),
                    if (game.gameSeed.isNotEmpty) ...[
                      const SizedBox(height: DmSpacing.xl),
                      const Divider(),
                      const SizedBox(height: DmSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Attempt #${session.attemptNumber}',
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            'Config v${game.configVersion}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Spacer(),
              DmButton(
                label: 'Start Game',
                icon: Icons.play_arrow_rounded,
                expand: true,
                onPressed: () {
                  ref.read(challengeSessionProvider.notifier).beginCountdown();
                  context.push('/session/play');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
