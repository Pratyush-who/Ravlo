import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_state_views.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/challenges/presentation/challenges_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class GamesCatalogScreen extends ConsumerWidget {
  const GamesCatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(gamesCatalogProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('All 10 Games'),
        actions: [
          IconButton(
            tooltip: 'Refresh catalog',
            onPressed: () => ref.invalidate(gamesCatalogProvider),
            icon: const Icon(Icons.refresh, size: 20),
          ),
          const SizedBox(width: DmSpacing.xs),
        ],
      ),
      body: DmPageContainer(
        maxWidth: 920,
        child: catalogAsync.when(
          loading: () => const DmLoadingView(message: 'Loading catalog...'),
          error: (err, _) => DmErrorView(
            title: 'Catalog unavailable',
            message: err.toString(),
            onRetry: () => ref.invalidate(gamesCatalogProvider),
          ),
          data: (games) => ListView.separated(
            padding: const EdgeInsets.all(DmSpacing.xl),
            itemCount: games.length,
            separatorBuilder: (_, _) => const SizedBox(height: DmSpacing.md),
            itemBuilder: (context, index) {
              final game = games[index];
              return DmCard(
                padding: const EdgeInsets.all(DmSpacing.lg),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: DmColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(DmRadius.sm),
                        border: Border.all(color: DmColors.border),
                      ),
                      child: Text(
                        '${game.sortOrder}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: DmColors.accentBright,
                        ),
                      ),
                    ),
                    const SizedBox(width: DmSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(game.name, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            game.description,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: DmSpacing.md),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        DmStatusBadge(
                          label: game.category.toUpperCase(),
                          tone: DmBadgeTone.neutral,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${game.maxScore} pts',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: DmColors.accentBright,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
