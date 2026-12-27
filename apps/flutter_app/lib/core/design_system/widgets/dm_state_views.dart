import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:flutter/material.dart';

class DmLoadingView extends StatelessWidget {
  const DmLoadingView({this.message = 'Loading...', super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(DmSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: DmColors.accent,
              ),
            ),
            const SizedBox(height: DmSpacing.lg),
            Text(message, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class DmErrorView extends StatelessWidget {
  const DmErrorView({
    required this.title,
    required this.message,
    this.onRetry,
    super.key,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Container(
            padding: const EdgeInsets.all(DmSpacing.xl),
            decoration: BoxDecoration(
              color: DmColors.surface,
              borderRadius: BorderRadius.circular(DmRadius.lg),
              border: Border.all(color: DmColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 28,
                  color: DmColors.textMuted,
                ),
                const SizedBox(height: DmSpacing.md),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: DmSpacing.xs),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: DmSpacing.lg),
                  DmButton(
                    label: 'Retry',
                    variant: DmButtonVariant.secondary,
                    icon: Icons.refresh,
                    onPressed: onRetry,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DmEmptyView extends StatelessWidget {
  const DmEmptyView({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: DmColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(DmRadius.md),
                  border: Border.all(color: DmColors.border),
                ),
                child: Icon(icon, color: DmColors.textSecondary, size: 22),
              ),
              const SizedBox(height: DmSpacing.lg),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: DmSpacing.xs),
              Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (action != null) ...[
                const SizedBox(height: DmSpacing.lg),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
