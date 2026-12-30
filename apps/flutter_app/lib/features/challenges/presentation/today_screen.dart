import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_state_views.dart';
import 'package:daily_mind/features/challenges/domain/daily_challenge.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/challenges/presentation/challenges_providers.dart';
import 'package:daily_mind/features/games/local_catalog.dart';
import 'package:daily_mind/features/session/domain/session_state.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challengeAsync = ref.watch(todayChallengeProvider);
    final session = ref.watch(challengeSessionProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: DmSpacing.xl,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BrandDot(),
            SizedBox(width: 10),
            Text(
              'Daily Mind',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: DmColors.textPrimary,
              ),
            ),
          ],
        ),
        actions: [
          _TopNavPill(
            icon: Icons.leaderboard_outlined,
            label: 'Board',
            onTap: () => context.push('/leaderboard'),
          ),
          IconButton(
            tooltip: 'All 10 games',
            onPressed: () => context.push('/games'),
            icon: const Icon(Icons.grid_view_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.person_outline_rounded, size: 21),
          ),
          const SizedBox(width: DmSpacing.sm),
        ],
      ),
      body: DmPageContainer(
        maxWidth: 600,
        child: challengeAsync.when(
          loading: () => const DmTodaySkeleton(),
          error: (_, _) => _OfflineTodayView(
            onRefresh: () => ref.invalidate(todayChallengeProvider),
          ),
          data: (challenge) => _TodayContent(
            challenge: challenge,
            session: session,
          ),
        ),
      ),
    );
  }
}

class _BrandDot extends StatelessWidget {
  const _BrandDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: const BoxDecoration(
        color: DmColors.accent,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _TopNavPill extends StatelessWidget {
  const _TopNavPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DmRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: DmColors.surfaceElevated,
            borderRadius: BorderRadius.circular(DmRadius.pill),
            border: Border.all(color: DmColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: DmColors.textPrimary),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: DmColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineTodayView extends ConsumerWidget {
  const _OfflineTodayView({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    final games = buildOfflinePracticeSet(today);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: DmSpacing.xl,
        vertical: DmSpacing.lg,
      ),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$today  ·  Offline practice',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: DmColors.warning,
              ),
            ),
            InkWell(
              onTap: onRefresh,
              borderRadius: BorderRadius.circular(DmRadius.sm),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh_rounded,
                        size: 14, color: DmColors.textSecondary),
                    SizedBox(width: 4),
                    Text(
                      'Retry',
                      style: TextStyle(
                        fontSize: 12,
                        color: DmColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: DmSpacing.sm),
        Text(
          '5 games. 100 points.',
          style: theme.textTheme.displaySmall?.copyWith(
            fontSize: 32,
            letterSpacing: -0.9,
          ),
        ),
        const SizedBox(height: DmSpacing.xs),
        Text(
          'Unranked while offline. Tap any game below to jump right in.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: DmSpacing.xl),
        DmButton(
          label: 'Play 5-Game Practice',
          expand: true,
          onPressed: () {
            ref.read(challengeSessionProvider.notifier).startOfflinePractice();
            context.push('/session/instructions');
          },
        ),
        const SizedBox(height: DmSpacing.xxl),
        const Divider(),
        for (var i = 0; i < games.length; i++) ...[
          _GameRow(
            index: i + 1,
            game: games[i],
            onTap: () {
              ref
                  .read(challengeSessionProvider.notifier)
                  .startSingleGamePractice(games[i]);
              context.push('/session/instructions');
            },
          ),
          const Divider(),
        ],
        const SizedBox(height: DmSpacing.lg),
        Center(
          child: TextButton(
            onPressed: () => context.push('/games'),
            child: const Text(
              'Browse all 10 games',
              style: TextStyle(
                fontSize: 13,
                color: DmColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TodayContent extends ConsumerWidget {
  const _TodayContent({
    required this.challenge,
    required this.session,
  });

  final DailyChallenge challenge;
  final ChallengeSessionState session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final localAttemptsAsync =
        ref.watch(todayLocalAttemptsProvider(challenge.challengeDate));
    final attempts = localAttemptsAsync.asData?.value ?? const [];

    final attemptsUsed = attempts.length;
    final attemptsRemaining =
        (challenge.maxAttempts - attemptsUsed).clamp(0, challenge.maxAttempts);

    PersistedAttemptRecord? bestAttempt;
    for (final a in attempts) {
      if (bestAttempt == null || a.totalScore > bestAttempt.totalScore) {
        bestAttempt = a;
      }
    }

    final hasPending = session.challengeDate == challenge.challengeDate &&
        session.phase == SessionPhase.syncPending;
    final hasInProgress = session.challengeDate == challenge.challengeDate &&
        session.hasActiveAttempt &&
        session.phase != SessionPhase.syncPending &&
        !session.isPractice;

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: DmSpacing.xl,
        vertical: DmSpacing.lg,
      ),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              challenge.challengeDate,
              style: theme.textTheme.bodySmall?.copyWith(
                color: DmColors.textMuted,
              ),
            ),
            if (challenge.isFromCache)
              const Text(
                'Cached offline',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: DmColors.warning,
                ),
              ),
          ],
        ),
        const SizedBox(height: DmSpacing.sm),
        Text(
          "Today's Challenge",
          style: theme.textTheme.displaySmall?.copyWith(
            fontSize: 34,
            letterSpacing: -1.0,
          ),
        ),
        const SizedBox(height: DmSpacing.sm),
        Row(
          children: [
            Text(
              '$attemptsRemaining/${challenge.maxAttempts} attempts left',
              style: theme.textTheme.bodyMedium,
            ),
            const Text('  ·  ', style: TextStyle(color: DmColors.textMuted)),
            Text(
              bestAttempt != null
                  ? 'Best ${bestAttempt.totalScore}/100'
                  : '5 games · 100 pts',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: bestAttempt != null
                    ? DmColors.textPrimary
                    : DmColors.textSecondary,
                fontWeight:
                    bestAttempt != null ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
        const SizedBox(height: DmSpacing.xl),
        if (hasPending)
          DmButton(
            label: 'Sync Pending Score',
            expand: true,
            onPressed: () => context.push('/session/results'),
          )
        else if (hasInProgress)
          DmButton(
            label:
                'Resume Game ${session.currentGameIndex + 1} of ${session.games.length}',
            expand: true,
            onPressed: () {
              if (session.phase == SessionPhase.gameCompleted) {
                context.push('/session/game-result');
              } else if (session.phase == SessionPhase.playing) {
                context.push('/session/play');
              } else {
                context.push('/session/instructions');
              }
            },
          )
        else
          DmButton(
            label: attemptsRemaining > 0 ? 'Play Today' : 'Done for Today',
            expand: true,
            onPressed: attemptsRemaining > 0
                ? () async {
                    final ok = await ref
                        .read(challengeSessionProvider.notifier)
                        .startNewAttempt(challenge);
                    if (ok && context.mounted) {
                      context.push('/session/instructions');
                    }
                  }
                : null,
          ),
        const SizedBox(height: DmSpacing.xxl),
        const Divider(),
        for (var i = 0; i < challenge.games.length; i++) ...[
          _GameRow(
            index: i + 1,
            game: challenge.games[i],
            onTap: () {
              ref
                  .read(challengeSessionProvider.notifier)
                  .startSingleGamePractice(challenge.games[i]);
              context.push('/session/instructions');
            },
          ),
          const Divider(),
        ],
        const SizedBox(height: DmSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => context.push('/games'),
              child: const Text(
                'All 10 games',
                style: TextStyle(fontSize: 13, color: DmColors.textSecondary),
              ),
            ),
            const Text('·', style: TextStyle(color: DmColors.textMuted)),
            TextButton(
              onPressed: () => context.push('/leaderboard'),
              child: const Text(
                'View standings',
                style: TextStyle(fontSize: 13, color: DmColors.textSecondary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({
    required this.index,
    required this.game,
    required this.onTap,
  });

  final int index;
  final MiniGame game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      hoverColor: DmColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 2),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                index.toString().padLeft(2, '0'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DmColors.textMuted,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(game.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    game.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: DmSpacing.md),
            Text(
              '${game.maxScore}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: DmColors.textMuted,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: DmColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
