import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

enum DmBadgeTone { neutral, accent, success, warning, danger }

class DmStatusBadge extends StatelessWidget {
  const DmStatusBadge({
    required this.label,
    this.tone = DmBadgeTone.neutral,
    this.icon,
    super.key,
  });

  final String label;
  final DmBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (tone) {
      case DmBadgeTone.neutral:
        bg = DmColors.surfaceElevated;
        fg = DmColors.textSecondary;
      case DmBadgeTone.accent:
        bg = DmColors.accentMuted;
        fg = DmColors.accentBright;
      case DmBadgeTone.success:
        bg = DmColors.successMuted;
        fg = DmColors.success;
      case DmBadgeTone.warning:
        bg = DmColors.warningMuted;
        fg = DmColors.warning;
      case DmBadgeTone.danger:
        bg = DmColors.dangerMuted;
        fg = DmColors.danger;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(DmRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
