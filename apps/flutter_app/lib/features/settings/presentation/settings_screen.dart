import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/challenges/presentation/challenges_providers.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmClearCache(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DmColors.surfaceElevated,
        title: const Text('Clear cached data?'),
        content: const Text(
          'This removes cached daily challenges and resets the intro flag. Your installation token and completed history stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await ref.read(localStoreProvider).clearCacheNamespace('challenges');
    await ref.read(introSeenProvider.notifier).reset();
    ref.invalidate(todayChallengeProvider);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local challenge cache cleared.')),
      );
    }
  }

  Future<void> _confirmClearSession(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DmColors.surfaceElevated,
        title: const Text('Discard active session?'),
        content: const Text(
          'This clears the local active session pointer on this device. Already-submitted attempts remain on the server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: DmColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await ref.read(challengeSessionProvider.notifier).clearSession();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Active local session cleared.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final soundEnabled = ref.watch(soundEnabledProvider);
    final config = ref.watch(appConfigProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: DmPageContainer(
        maxWidth: 720,
        child: ListView(
          padding: const EdgeInsets.all(DmSpacing.xl),
          children: [
            Text('Preferences', style: theme.textTheme.labelMedium),
            const SizedBox(height: DmSpacing.sm),
            DmCard(
              padding: const EdgeInsets.symmetric(
                horizontal: DmSpacing.lg,
                vertical: DmSpacing.sm,
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Sound Effects', style: theme.textTheme.titleMedium),
                subtitle: Text(
                  'Audio cues during countdown and games',
                  style: theme.textTheme.bodySmall,
                ),
                value: soundEnabled,
                activeThumbColor: DmColors.accentBright,
                onChanged: (v) =>
                    ref.read(soundEnabledProvider.notifier).toggle(v),
              ),
            ),
            const SizedBox(height: DmSpacing.xxl),
            Text('Privacy', style: theme.textTheme.labelMedium),
            const SizedBox(height: DmSpacing.sm),
            DmCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Anonymous by design',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: DmSpacing.xs),
                  Text(
                    'Daily Mind never asks for your email, password, phone number, or social login. Your device holds a random token whose SHA-256 hash is stored on the server.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: DmSpacing.xxl),
            Text('Local Data Controls', style: theme.textTheme.labelMedium),
            const SizedBox(height: DmSpacing.sm),
            DmCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: DmSpacing.md,
                    runSpacing: DmSpacing.md,
                    children: [
                      DmButton(
                        label: 'Clear Challenge Cache',
                        variant: DmButtonVariant.secondary,
                        onPressed: () => _confirmClearCache(context, ref),
                      ),
                      DmButton(
                        label: 'Replay Intro',
                        variant: DmButtonVariant.secondary,
                        onPressed: () => context.go('/intro'),
                      ),
                      DmButton(
                        label: 'Discard Active Session',
                        variant: DmButtonVariant.danger,
                        onPressed: () => _confirmClearSession(context, ref),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: DmSpacing.xxl),
            Text('Environment', style: theme.textTheme.labelMedium),
            const SizedBox(height: DmSpacing.sm),
            DmCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('API Base URL', style: theme.textTheme.labelSmall),
                  const SizedBox(height: 2),
                  SelectableText(
                    config.apiBaseUrl,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: DmSpacing.md),
                  Text('Environment', style: theme.textTheme.labelSmall),
                  const SizedBox(height: 2),
                  Text(config.appEnv, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
