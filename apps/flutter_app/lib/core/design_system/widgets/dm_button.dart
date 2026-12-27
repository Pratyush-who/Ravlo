import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

enum DmButtonVariant { primary, secondary, ghost, danger }

class DmButton extends StatelessWidget {
  const DmButton({
    required this.label,
    required this.onPressed,
    this.variant = DmButtonVariant.primary,
    this.icon,
    this.loading = false,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final DmButtonVariant variant;
  final IconData? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;

    Color bg;
    Color fg;
    BorderSide side;

    switch (variant) {
      case DmButtonVariant.primary:
        bg = enabled ? DmColors.accent : DmColors.surfaceHover;
        fg = enabled ? Colors.white : DmColors.textMuted;
        side = BorderSide.none;
      case DmButtonVariant.secondary:
        bg = DmColors.surfaceElevated;
        fg = enabled ? DmColors.textPrimary : DmColors.textMuted;
        side = BorderSide(
          color: enabled ? DmColors.borderStrong : DmColors.border,
        );
      case DmButtonVariant.ghost:
        bg = Colors.transparent;
        fg = enabled ? DmColors.textSecondary : DmColors.textMuted;
        side = BorderSide.none;
      case DmButtonVariant.danger:
        bg = DmColors.dangerMuted;
        fg = enabled ? DmColors.danger : DmColors.textMuted;
        side = BorderSide(
          color: enabled ? DmColors.danger.withValues(alpha: 0.4) : DmColors.border,
        );
    }

    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: DmSpacing.sm),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          );

    final button = Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DmRadius.md),
        side: side,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: DmSpacing.xl),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );

    if (expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
