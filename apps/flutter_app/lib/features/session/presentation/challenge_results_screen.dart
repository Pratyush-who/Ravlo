import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_progress.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/session/domain/session_state.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ChallengeResultsScreen extends ConsumerWidget {
  const ChallengeResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(challengeSessionProvider);
    final theme = Theme.of(context);

    final isSynced = session.phase == SessionPhase.synced;
    final isFlagged = session.validationStatus == 'flagged';

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Daily Results'),
      ),
      body: DmPageContainer(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.all(DmSpacing.xl),
          children: [
            DmCard(
              padding: const EdgeInsets.all(DmSpacing.xxl),
              child: Column(
                children: [
                  DmStatusBadge(
                    label: isSynced
                        ? (isFlagged
                            ? 'SERVER FLAGGED'
                            : 'SERVER ACCEPTED')
                        : 'SYNC PENDING',
                    tone: isSynced
                        ? (isFlagged
                            ? DmBadgeTone.warning
                            : DmBadgeTone.success)
                        : DmBadgeTone.warning,
                    icon: isSynced
                        ? (isFlagged
                            ? Icons.flag_outlined
                            : Icons.verified_outlined)
                        : Icons.schedule,
                  ),
                  const SizedBox(height: DmSpacing.xl),
                  DmScoreRing(
                    score: session.totalScore,
                    maxScore: 100,
                    size: 148,
                  ),
                  const SizedBox(height: DmSpacing.lg),
                  Text(
                    'Attempt #${session.attemptNumber}  ·  ${session.challengeDate}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (!isSynced && session.syncError != null) ...[
                    const SizedBox(height: DmSpacing.md),
                    Text(
                      session.syncError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DmColors.warning,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (!isSynced) ...[
                    const SizedBox(height: DmSpacing.lg),
                    DmButton(
                      label: 'Retry Sync',
                      icon: Icons.sync,
                      onPressed: () => ref
                          .read(challengeSessionProvider.notifier)
                          .syncPendingAttempt(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: DmSpacing.xxl),
            Text('Game Breakdown', style: theme.textTheme.titleLarge),
            const SizedBox(height: DmSpacing.md),
            DmCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < session.games.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DmSpacing.lg,
                        vertical: DmSpacing.md,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${i + 1}.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              session.games[i].name,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                          Text(
                            i < session.completedResults.length
                                ? '${session.completedResults[i].score} / 20'
                                : '—',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: DmColors.accentBright,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: DmSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: DmButton(
                    label: 'Leaderboard',
                    variant: DmButtonVariant.secondary,
                    icon: Icons.leaderboard_outlined,
                    onPressed: () => context.go('/leaderboard'),
                  ),
                ),
                const SizedBox(width: DmSpacing.md),
                Expanded(
                  child: DmButton(
                    label: 'Back to Home',
                    onPressed: () => context.go('/today'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
