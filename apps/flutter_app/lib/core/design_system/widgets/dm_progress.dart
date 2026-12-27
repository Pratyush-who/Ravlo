import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

/// 5-segment progress indicator for the daily challenge flow.
class DmChallengeProgressBar extends StatelessWidget {
  const DmChallengeProgressBar({
    required this.total,
    required this.completedCount,
    this.activeIndex,
    super.key,
  });

  final int total;
  final int completedCount;
  final int? activeIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: DmDurations.normal,
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DmRadius.pill),
                color: i < completedCount
                    ? DmColors.accent
                    : (activeIndex == i
                        ? DmColors.accentBright.withValues(alpha: 0.55)
                        : DmColors.border),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class DmScoreRing extends StatelessWidget {
  const DmScoreRing({
    required this.score,
    required this.maxScore,
    this.size = 116,
    this.label,
    super.key,
  });

  final int score;
  final int maxScore;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final ratio = maxScore > 0 ? (score / maxScore).clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: 7,
              valueColor: const AlwaysStoppedAnimation<Color>(DmColors.border),
            ),
          ),
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: ratio,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              valueColor: const AlwaysStoppedAnimation<Color>(DmColors.accent),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: TextStyle(
                  fontSize: size * 0.28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: DmColors.textPrimary,
                ),
              ),
              Text(
                label ?? '/ $maxScore',
                style: const TextStyle(
                  fontSize: 12,
                  color: DmColors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
