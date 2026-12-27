import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

class DmCard extends StatelessWidget {
  const DmCard({
    required this.child,
    this.padding = const EdgeInsets.all(DmSpacing.lg),
    this.onTap,
    this.highlighted = false,
    this.color,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool highlighted;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final borderColor = highlighted ? DmColors.accent : DmColors.border;
    final bgColor = color ?? DmColors.surface;

    return AnimatedContainer(
      duration: DmDurations.fast,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(DmRadius.lg),
        border: Border.all(
          color: borderColor,
          width: highlighted ? 1.25 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: DmColors.surfaceHover.withValues(alpha: 0.45),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}
