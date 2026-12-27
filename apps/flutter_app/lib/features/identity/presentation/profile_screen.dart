import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/design_system/widgets/dm_game_canvas.dart';
import 'package:daily_mind/core/design_system/widgets/dm_state_views.dart';
import 'package:daily_mind/core/design_system/widgets/dm_status_badge.dart';
import 'package:daily_mind/features/identity/presentation/identity_providers.dart';
import 'package:daily_mind/features/session/presentation/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameController = TextEditingController();
  bool _saving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(identityControllerProvider.notifier)
          .updateDisplayName(_nameController.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Display name updated.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update display name: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final identityAsync = ref.watch(identityControllerProvider);
    final historyAsync = ref.watch(attemptHistoryProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined, size: 20),
          ),
          const SizedBox(width: DmSpacing.xs),
        ],
      ),
      body: DmPageContainer(
        maxWidth: 760,
        child: identityAsync.when(
          loading: () => const DmLoadingView(message: 'Loading profile...'),
          error: (err, _) => DmErrorView(
            title: 'Profile unavailable',
            message: err.toString(),
            onRetry: () => ref.invalidate(identityControllerProvider),
          ),
          data: (identity) {
            if (!_initialized) {
              _nameController.text = identity.displayName ?? '';
              _initialized = true;
            }
            final history = historyAsync.asData?.value ?? const [];
            var personalBest = 0;
            for (final h in history) {
              if (h.validationStatus == 'accepted' &&
                  h.totalScore > personalBest) {
                personalBest = h.totalScore;
              }
            }

            return ListView(
              padding: const EdgeInsets.all(DmSpacing.xl),
              children: [
                DmCard(
                  padding: const EdgeInsets.all(DmSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  identity.effectiveLabel,
                                  style: theme.textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Anonymous installation • No account required',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          DmStatusBadge(
                            label: identity.syncedWithServer
                                ? 'Synced'
                                : 'Offline',
                            tone: identity.syncedWithServer
                                ? DmBadgeTone.success
                                : DmBadgeTone.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: DmSpacing.xl),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStat(
                              label: 'PERSONAL BEST',
                              value: personalBest > 0
                                  ? '$personalBest / 100'
                                  : '—',
                            ),
                          ),
                          const SizedBox(width: DmSpacing.md),
                          Expanded(
                            child: _MiniStat(
                              label: 'TOTAL ATTEMPTS',
                              value: '${history.length}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: DmSpacing.xl),
                      TextField(
                        controller: _nameController,
                        maxLength: 40,
                        decoration: const InputDecoration(
                          labelText: 'Optional Display Name',
                          hintText: 'Anonymous Mind',
                        ),
                      ),
                      const SizedBox(height: DmSpacing.sm),
                      Wrap(
                        spacing: DmSpacing.md,
                        runSpacing: DmSpacing.sm,
                        children: [
                          DmButton(
                            label: 'Save Name',
                            loading: _saving,
                            onPressed: _saveName,
                          ),
                          DmButton(
                            label: 'Sync Identity',
                            variant: DmButtonVariant.secondary,
                            icon: Icons.sync,
                            onPressed: () => ref
                                .read(identityControllerProvider.notifier)
                                .syncWithServer(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DmSpacing.xxl),
                Text(
                  'Attempt History',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: DmSpacing.md),
                historyAsync.when(
                  loading: () => const DmLoadingView(message: 'Loading...'),
                  error: (err, _) => DmErrorView(
                    title: 'History unavailable',
                    message: err.toString(),
                    onRetry: () => ref.invalidate(attemptHistoryProvider),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return const DmEmptyView(
                        icon: Icons.history_outlined,
                        title: 'No attempts yet',
                        message:
                            'Complete a daily challenge to see your personal best and full breakdown here.',
                      );
                    }
                    return DmCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.all(DmSpacing.lg),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${items[i].challengeDate} • Attempt #${items[i].attemptNumber}',
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        DmStatusBadge(
                                          label: items[i]
                                              .validationStatus
                                              .toUpperCase(),
                                          tone: switch (
                                              items[i].validationStatus) {
                                            'accepted' => DmBadgeTone.success,
                                            'flagged' => DmBadgeTone.warning,
                                            'rejected' => DmBadgeTone.danger,
                                            _ => DmBadgeTone.neutral,
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${items[i].totalScore} / 100',
                                    style: theme.textTheme.titleLarge,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DmSpacing.md),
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
          Text(value, style: theme.textTheme.titleLarge),
        ],
      ),
    );
  }
}
