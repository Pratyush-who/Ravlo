import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:flutter/material.dart';

/// Smooth pulsing placeholder block used for skeleton loaders.
class DmSkeletonBox extends StatefulWidget {
  const DmSkeletonBox({
    this.width = double.infinity,
    required this.height,
    this.radius = DmRadius.sm,
    super.key,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<DmSkeletonBox> createState() => _DmSkeletonBoxState();
}

class _DmSkeletonBoxState extends State<DmSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.85).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: DmColors.surfaceElevated,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Clean skeleton loader matching the actual Today screen layout.
class DmTodaySkeleton extends StatelessWidget {
  const DmTodaySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: DmSpacing.xl,
        vertical: DmSpacing.lg,
      ),
      children: [
        const DmSkeletonBox(width: 96, height: 12),
        const SizedBox(height: DmSpacing.sm),
        const DmSkeletonBox(width: 220, height: 34),
        const SizedBox(height: DmSpacing.md),
        const DmSkeletonBox(width: 170, height: 14),
        const SizedBox(height: DmSpacing.xl),
        const DmSkeletonBox(height: 48, radius: DmRadius.md),
        const SizedBox(height: DmSpacing.xxl),
        const Divider(),
        for (var i = 0; i < 5; i++) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                DmSkeletonBox(width: 22, height: 14),
                SizedBox(width: DmSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DmSkeletonBox(width: 132, height: 15),
                      SizedBox(height: 6),
                      DmSkeletonBox(width: 210, height: 11),
                    ],
                  ),
                ),
                SizedBox(width: DmSpacing.md),
                DmSkeletonBox(width: 20, height: 14),
              ],
            ),
          ),
          const Divider(),
        ],
      ],
    );
  }
}

/// Sleek skeleton list loader for leaderboard, profile, and catalog views.
class DmLoadingView extends StatelessWidget {
  const DmLoadingView({this.message = 'Loading...', this.rows = 5, super.key});

  final String message;
  final int rows;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(DmSpacing.xl),
      itemCount: rows,
      separatorBuilder: (_, _) => const SizedBox(height: DmSpacing.md),
      itemBuilder: (_, _) => const DmSkeletonBox(height: 56, radius: DmRadius.md),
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
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 26,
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
                  label: 'Try Again',
                  variant: DmButtonVariant.secondary,
                  onPressed: onRetry,
                ),
              ],
            ],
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
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(DmSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: DmColors.textMuted, size: 28),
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
