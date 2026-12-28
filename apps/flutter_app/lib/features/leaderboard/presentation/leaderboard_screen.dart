import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_state_views.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/leaderboard/presentation/leaderboard_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaderboardAsync = ref.watch(dailyLeaderboardProvider);
    final myRankAsync = ref.watch(myDailyRankProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaderboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh leaderboard',
            onPressed: () {
              ref.invalidate(dailyLeaderboardProvider);
              ref.invalidate(myDailyRankProvider);
            },
            icon: const Icon(Icons.refresh, size: 20),
          ),
          const SizedBox(width: DmSpacing.xs),
        ],
      ),
      body: DmPageContainer(
        maxWidth: 820,
        child: leaderboardAsync.when(
          loading: () => const DmLoadingView(message: 'Loading standings...'),
          error: (err, _) => DmErrorView(
            title: 'Leaderboard unavailable',
            message: err.toString(),
            onRetry: () {
              ref.invalidate(dailyLeaderboardProvider);
              ref.invalidate(myDailyRankProvider);
            },
          ),
          data: (cachedResult) {
            final page = cachedResult.page;
            final myEntry = myRankAsync.asData?.value?.entry;
            final ts = cachedResult.cachedAtUtc;
            final hh = ts.hour.toString().padLeft(2, '0');
            final mm = ts.minute.toString().padLeft(2, '0');
            return ListView(
              padding: const EdgeInsets.all(DmSpacing.xl),
              children: [
                Wrap(
                  spacing: DmSpacing.sm,
                  runSpacing: DmSpacing.sm,
                  children: [
                    DmStatusBadge(
                      label: page.challengeDate,
                      tone: DmBadgeTone.accent,
                    ),
                    DmStatusBadge(
                      label: '${page.totalPlayers} ranked',
                      tone: DmBadgeTone.neutral,
                    ),
                    if (cachedResult.isFromCache)
                      DmStatusBadge(
                        label: 'Cached · $hh:$mm UTC',
                        tone: DmBadgeTone.warning,
                        icon: Icons.cloud_off_rounded,
                      ),
                  ],
                ),
                const SizedBox(height: DmSpacing.lg),
                if (myEntry != null) ...[
                  DmCard(
                    highlighted: true,
                    padding: const EdgeInsets.all(DmSpacing.lg),
                    child: Row(
                      children: [
                        Text(
                          '#${myEntry.rank}',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: DmColors.accentBright,
                          ),
                        ),
                        const SizedBox(width: DmSpacing.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                myEntry.displayName,
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                'Your best accepted attempt • ${(myEntry.totalDurationMs / 1000).toStringAsFixed(1)}s',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${myEntry.score} / 100',
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: DmSpacing.xl),
                ],
                if (page.entries.isEmpty)
                  const DmEmptyView(
                    icon: Icons.leaderboard_outlined,
                    title: 'No accepted standings yet',
                    message:
                        'Only each player\'s highest server-accepted completed attempt appears here. Equal scores share a rank.',
                  )
                else
                  DmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < page.entries.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: DmSpacing.lg,
                              vertical: DmSpacing.md,
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 44,
                                  child: Text(
                                    '#${page.entries[i].rank}',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      color: page.entries[i].rank <= 3
                                          ? DmColors.accentBright
                                          : DmColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        page.entries[i].displayName,
                                        style: theme.textTheme.bodyLarge,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${(page.entries[i].totalDurationMs / 1000).toStringAsFixed(1)}s total',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${page.entries[i].score}',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: DmColors.textPrimary,
                                  ),
                                ),
                                const Text(
                                  ' / 100',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: DmColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
