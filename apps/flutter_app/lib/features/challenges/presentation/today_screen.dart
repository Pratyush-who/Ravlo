import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_state_views.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/challenges/domain/daily_challenge.dart';
import 'package:daily_mind/features/challenges/presentation/challenges_providers.dart';
import 'package:daily_mind/features/identity/presentation/identity_providers.dart';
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
    final identityAsync = ref.watch(identityControllerProvider);
    final session = ref.watch(challengeSessionProvider);
    final theme = Theme.of(context);

    final isIdentityOffline =
        identityAsync.asData?.value.syncedWithServer == false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Mind'),
        actions: [
          if (isIdentityOffline)
            const Padding(
              padding: EdgeInsets.only(right: DmSpacing.sm),
              child: DmStatusBadge(
                label: 'Offline',
                tone: DmBadgeTone.warning,
                icon: Icons.cloud_off_rounded,
              ),
            ),
          IconButton(
            tooltip: 'Refresh challenge',
            onPressed: () {
              ref.invalidate(todayChallengeProvider);
              ref.invalidate(identityControllerProvider);
            },
            icon: const Icon(Icons.refresh, size: 20),
          ),
          const SizedBox(width: DmSpacing.xs),
        ],
      ),
      body: DmPageContainer(
        maxWidth: 920,
        child: challengeAsync.when(
          loading: () =>
              const DmLoadingView(message: 'Loading today\'s challenge...'),
          error: (err, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DmErrorView(
                  title: 'No cached challenge available',
                  message: err.toString(),
                  onRetry: () => ref.invalidate(todayChallengeProvider),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: DmSpacing.xl),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: DmButton(
                      label: 'Start Offline Practice (Unranked)',
                      variant: DmButtonVariant.secondary,
                      icon: Icons.offline_bolt_outlined,
                      expand: true,
                      onPressed: () {
                        ref
                            .read(challengeSessionProvider.notifier)
                            .startOfflinePractice();
                        context.push('/session/instructions');
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          data: (challenge) => _TodayContent(
            challenge: challenge,
            session: session,
            isIdentityOffline: isIdentityOffline,
            theme: theme,
          ),
        ),
      ),
    );
  }
}

class _TodayContent extends ConsumerWidget {
  const _TodayContent({
    required this.challenge,
    required this.session,
    required this.isIdentityOffline,
    required this.theme,
  });

  final DailyChallenge challenge;
  final ChallengeSessionState session;
  final bool isIdentityOffline;
  final ThemeData theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    final hasPendingForToday = session.challengeDate == challenge.challengeDate &&
        session.phase == SessionPhase.syncPending;
    final hasInProgressForToday =
        session.challengeDate == challenge.challengeDate &&
            session.hasActiveAttempt &&
            session.phase != SessionPhase.syncPending;

    return ListView(
      padding: const EdgeInsets.all(DmSpacing.xl),
      children: [
        if (challenge.isFromCache || isIdentityOffline) ...[
          DmCard(
            color: DmColors.warningMuted,
            padding: const EdgeInsets.symmetric(
              horizontal: DmSpacing.lg,
              vertical: DmSpacing.md,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 16,
                  color: DmColors.warning,
                ),
                const SizedBox(width: DmSpacing.sm),
                Expanded(
                  child: Text(
                    'Showing cached data. Completed attempts save locally as pending until synced.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: DmColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DmSpacing.lg),
        ],
        // Hero summary card
        DmCard(
          padding: const EdgeInsets.all(DmSpacing.xl),
          highlighted: hasInProgressForToday || hasPendingForToday,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: DmSpacing.sm,
                runSpacing: DmSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DmStatusBadge(
                    label: challenge.challengeDate,
                    tone: DmBadgeTone.accent,
                    icon: Icons.calendar_today_outlined,
                  ),
                  DmStatusBadge(
                    label: challenge.status.toUpperCase(),
                    tone: challenge.status == 'locked'
                        ? DmBadgeTone.warning
                        : DmBadgeTone.neutral,
                  ),
                  if (hasPendingForToday)
                    const DmStatusBadge(
                      label: 'Sync pending',
                      tone: DmBadgeTone.warning,
                      icon: Icons.schedule,
                    ),
                ],
              ),
              const SizedBox(height: DmSpacing.lg),
              Text(
                "Today's Challenge",
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: DmSpacing.xs),
              Text(
                '5 games • 20 points each • 100 total',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: DmSpacing.xl),
              LayoutBuilder(
                builder: (context, constraints) {
                  final metrics = [
                    _MetricTile(
                      label: 'ATTEMPTS LEFT',
                      value: '$attemptsRemaining / ${challenge.maxAttempts}',
                    ),
                    _MetricTile(
                      label: 'BEST SCORE',
                      value: bestAttempt != null
                          ? '${bestAttempt.totalScore} / 100'
                          : '—',
                      subtitle: bestAttempt == null
                          ? null
                          : (bestAttempt.isLocalPending
                              ? 'Pending sync'
                              : 'Server ${bestAttempt.validationStatus}'),
                    ),
                    _MetricTile(
                      label: 'CONFIG',
                      value: 'v${challenge.configVersion}',
                    ),
                  ];

                  if (constraints.maxWidth >= 560) {
                    return Row(
                      children: [
                        for (var i = 0; i < metrics.length; i++) ...[
                          if (i > 0) const SizedBox(width: DmSpacing.md),
                          Expanded(child: metrics[i]),
                        ],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < metrics.length; i++) ...[
                        if (i > 0) const SizedBox(height: DmSpacing.sm),
                        metrics[i],
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: DmSpacing.xl),
              if (hasPendingForToday)
                DmButton(
                  label: 'Review & Sync Pending Attempt',
                  icon: Icons.sync,
                  expand: true,
                  onPressed: () => context.push('/session/results'),
                )
              else if (hasInProgressForToday)
                DmButton(
                  label:
                      'Resume Attempt #${session.attemptNumber} (Game ${session.currentGameIndex + 1}/5)',
                  icon: Icons.play_arrow_rounded,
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
                  label: attemptsRemaining > 0
                      ? 'Start Daily Challenge'
                      : 'All 3 Daily Attempts Used',
                  icon: attemptsRemaining > 0
                      ? Icons.play_arrow_rounded
                      : Icons.check_circle_outline,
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
            ],
          ),
        ),
        const SizedBox(height: DmSpacing.xxl),
        Text(
          'Selected Games',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: DmSpacing.xs),
        Text(
          'Fixed order for ${challenge.challengeDate} UTC',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: DmSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final isGrid = constraints.maxWidth >= 640;
            if (!isGrid) {
              return Column(
                children: [
                  for (var i = 0; i < challenge.games.length; i++) ...[
                    if (i > 0) const SizedBox(height: DmSpacing.md),
                    _GameCard(
                      index: i + 1,
                      name: challenge.games[i].name,
                      category: challenge.games[i].category,
                      description: challenge.games[i].description,
                      maxScore: challenge.games[i].maxScore,
                    ),
                  ],
                ],
              );
            }
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: challenge.games.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: DmSpacing.md,
                mainAxisSpacing: DmSpacing.md,
                mainAxisExtent: 122,
              ),
              itemBuilder: (context, index) {
                final g = challenge.games[index];
                return _GameCard(
                  index: index + 1,
                  name: g.name,
                  category: g.category,
                  description: g.description,
                  maxScore: g.maxScore,
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.subtitle,
  });

  final String label;
  final String value;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: DmSpacing.lg,
        vertical: DmSpacing.md,
      ),
      decoration: BoxDecoration(
        color: DmColors.surfaceElevated,
        borderRadius: BorderRadius.circular(DmRadius.md),
        border: Border.all(color: DmColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: DmColors.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.index,
    required this.name,
    required this.category,
    required this.description,
    required this.maxScore,
  });

  final int index;
  final String name;
  final String category;
  final String description;
  final int maxScore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DmCard(
      padding: const EdgeInsets.all(DmSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DmColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(DmRadius.sm),
                  border: Border.all(color: DmColors.border),
                ),
                child: Text(
                  '$index',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: DmColors.accentBright,
                  ),
                ),
              ),
              const SizedBox(width: DmSpacing.sm),
              Expanded(
                child: Text(
                  name,
                  style: theme.textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '$maxScore pts',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: DmColors.accentBright,
                ),
              ),
            ],
          ),
          const SizedBox(height: DmSpacing.sm),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: DmSpacing.xs),
          Text(
            category.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: DmColors.textMuted,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}
