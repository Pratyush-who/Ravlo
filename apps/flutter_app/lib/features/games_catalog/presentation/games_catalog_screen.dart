import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/features/challenges/presentation/challenges_providers.dart';
import 'package:daily_mind/features/games/local_catalog.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// All 10 playable mini-games. Falls back immediately to bundled catalog
/// when offline, and tapping any game launches it directly.
class GamesCatalogScreen extends ConsumerWidget {
  const GamesCatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogAsync = ref.watch(gamesCatalogProvider);
    final games = catalogAsync.asData?.value ?? kBundledMiniGames;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('All Games'),
      ),
      body: DmPageContainer(
        maxWidth: 600,
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: DmSpacing.xl,
            vertical: DmSpacing.md,
          ),
          children: [
            Text(
              'Practice any of the 10 games directly. Unranked.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: DmSpacing.lg),
            const Divider(),
            for (var i = 0; i < games.length; i++) ...[
              InkWell(
                onTap: () {
                  ref
                      .read(challengeSessionProvider.notifier)
                      .startSingleGamePractice(games[i]);
                  context.push('/session/instructions');
                },
                hoverColor: DmColors.surface,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text(
                          (i + 1).toString().padLeft(2, '0'),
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
                            Text(games[i].name, style: theme.textTheme.titleMedium),
                            const SizedBox(height: 2),
                            Text(
                              games[i].description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: DmSpacing.sm),
                      Text(
                        games[i].category,
                        style: const TextStyle(
                          fontSize: 12,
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
              ),
              const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}
