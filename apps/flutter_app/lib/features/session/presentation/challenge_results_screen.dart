import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_progress.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/challenges/presentation/challenges_providers.dart';
import 'package:daily_mind/features/leaderboard/presentation/leaderboard_providers.dart';
import 'package:daily_mind/features/session/domain/session_state.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:daily_mind/features/sharing/presentation/score_card_widget.dart';
import 'package:daily_mind/features/sharing/presentation/share_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ChallengeResultsScreen extends ConsumerWidget {
  const ChallengeResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(challengeSessionProvider);
    final challengeAsync = ref.watch(todayChallengeProvider);
    final myRankAsync = ref.watch(myDailyRankProvider);
    final localAttemptsAsync =
        ref.watch(todayLocalAttemptsProvider(session.challengeDate));
    final theme = Theme.of(context);

    final isPractice = session.isPractice;
    final isSynced = session.phase == SessionPhase.synced;
    final isFlagged = session.validationStatus == 'flagged';

    final localAttempts = localAttemptsAsync.asData?.value ?? const [];
    final maxAttempts = challengeAsync.asData?.value.maxAttempts ?? 3;
    final attemptsRemaining =
        (maxAttempts - localAttempts.length).clamp(0, maxAttempts);

    var bestToday = session.totalScore;
    for (final a in localAttempts) {
      if (a.totalScore > bestToday) bestToday = a.totalScore;
    }

    final currentRank = myRankAsync.asData?.value?.entry?.rank;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(isPractice ? 'Practice Results' : 'Daily Results'),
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
                    label: isPractice
                        ? 'OFFLINE PRACTICE · UNRANKED'
                        : (isSynced
                            ? (isFlagged
                                ? 'SERVER FLAGGED'
                                : 'SERVER ACCEPTED')
                            : 'SYNC PENDING'),
                    tone: isPractice
                        ? DmBadgeTone.neutral
                        : (isSynced
                            ? (isFlagged
                                ? DmBadgeTone.warning
                                : DmBadgeTone.success)
                            : DmBadgeTone.warning),
                    icon: isPractice
                        ? Icons.offline_bolt_outlined
                        : (isSynced
                            ? (isFlagged
                                ? Icons.flag_outlined
                                : Icons.verified_outlined)
                            : Icons.schedule),
                  ),
                  const SizedBox(height: DmSpacing.xl),
                  DmScoreRing(
                    score: session.totalScore,
                    maxScore: 100,
                    size: 148,
                  ),
                  const SizedBox(height: DmSpacing.lg),
                  Text(
                    isPractice
                        ? 'Practice run  ·  Not submitted to leaderboard'
                        : 'Attempt #${session.attemptNumber}  ·  ${session.challengeDate}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (!isPractice) ...[
                    const SizedBox(height: DmSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: _ResultStat(
                            label: 'BEST TODAY',
                            value: '$bestToday / 100',
                          ),
                        ),
                        const SizedBox(width: DmSpacing.sm),
                        Expanded(
                          child: _ResultStat(
                            label: 'REMAINING',
                            value: '$attemptsRemaining / $maxAttempts',
                          ),
                        ),
                        const SizedBox(width: DmSpacing.sm),
                        Expanded(
                          child: _ResultStat(
                            label: 'RANK',
                            value: currentRank != null ? '#$currentRank' : '—',
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (!isPractice && !isSynced && session.syncError != null) ...[
                    const SizedBox(height: DmSpacing.md),
                    Text(
                      session.syncError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DmColors.warning,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: DmSpacing.lg),
                  DmButton(
                    label: 'Share Score Card',
                    icon: Icons.ios_share_rounded,
                    expand: true,
                    onPressed: () {
                      final shareData = ShareScoreCardData(
                        challengeDate: session.challengeDate,
                        totalScore: session.totalScore,
                        gameNames:
                            session.games.map((g) => g.name).toList(),
                        gameScores: session.completedResults
                            .map((r) => r.score)
                            .toList(),
                        rank: isPractice ? null : currentRank,
                      );
                      showShareScoreSheet(context, ref, shareData);
                    },
                  ),
                  if (!isPractice && !isSynced) ...[
                    const SizedBox(height: DmSpacing.sm),
                    DmButton(
                      label: 'Retry Sync',
                      variant: DmButtonVariant.secondary,
                      icon: Icons.sync,
                      expand: true,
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
            if (!isPractice && attemptsRemaining > 0) ...[
              DmButton(
                label: 'Retry Full Challenge ($attemptsRemaining left)',
                variant: DmButtonVariant.secondary,
                icon: Icons.replay_rounded,
                expand: true,
                onPressed: () async {
                  final ch = challengeAsync.asData?.value;
                  if (ch == null) return;
                  final ok = await ref
                      .read(challengeSessionProvider.notifier)
                      .startNewAttempt(ch);
                  if (ok && context.mounted) {
                    context.go('/session/instructions');
                  }
                },
              ),
              const SizedBox(height: DmSpacing.md),
            ] else if (!isPractice && attemptsRemaining == 0) ...[
              DmCard(
                padding: const EdgeInsets.all(DmSpacing.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: DmColors.success,
                    ),
                    const SizedBox(width: DmSpacing.sm),
                    Text(
                      'All 3 daily attempts complete. Come back tomorrow UTC.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: DmColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: DmSpacing.md),
            ],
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

class _ResultStat extends StatelessWidget {
  const _ResultStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DmSpacing.sm,
        vertical: DmSpacing.md,
      ),
      decoration: BoxDecoration(
        color: DmColors.surfaceElevated,
        borderRadius: BorderRadius.circular(DmRadius.md),
        border: Border.all(color: DmColors.border),
      ),
      child: Column(
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}
