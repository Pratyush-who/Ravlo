import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

class ShareScoreCardData {
  const ShareScoreCardData({
    required this.challengeDate,
    required this.totalScore,
    required this.gameNames,
    required this.gameScores,
    this.rank,
  });

  final String challengeDate;
  final int totalScore;
  final List<String> gameNames;
  final List<int> gameScores;
  final int? rank;

  /// Deterministic Daily Mind challenge number based on UTC epoch 2026-01-01.
  int get challengeNumber {
    final epoch = DateTime.utc(2026, 1, 1);
    final parsed = DateTime.tryParse(challengeDate)?.toUtc() ?? epoch;
    final diff = parsed.difference(epoch).inDays;
    return diff >= 0 ? diff + 1 : 1;
  }

  String get publicUrl =>
      'https://dailymind.app/today?challenge=$challengeDate&ref=share';

  String buildShareText() {
    final bars = gameScores.map((s) => '$s/20').join(' · ');
    final rankPart = rank != null ? ' (Rank #$rank)' : '';
    return 'Daily Mind #$challengeNumber ($challengeDate)\n'
        'Score: $totalScore / 100$rankPart\n'
        '$bars\n'
        'Can you beat my score? $publicUrl';
  }
}

/// Branded dark-navy & electric-blue score card rendered locally to high-res PNG.
class BrandedScoreCard extends StatelessWidget {
  const BrandedScoreCard({
    required this.data,
    super.key,
  });

  final ShareScoreCardData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 360,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: DmColors.bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DmColors.borderStrong, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: DmColors.accentMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: DmColors.accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.blur_circular_rounded,
                      size: 16,
                      color: DmColors.accentBright,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Daily Mind',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: DmColors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
              Text(
                '#${data.challengeNumber}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: DmColors.accentBright,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            data.challengeDate,
            style: const TextStyle(
              fontSize: 12,
              color: DmColors.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${data.totalScore}',
                style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w700,
                  height: 0.95,
                  letterSpacing: -2,
                  color: DmColors.textPrimary,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 8, left: 6),
                child: Text(
                  '/ 100',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: DmColors.textMuted,
                  ),
                ),
              ),
              const Spacer(),
              if (data.rank != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: DmColors.accentMuted,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: DmColors.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'RANK #${data.rank}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: DmColors.accentBright,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: DmColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: DmColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < data.gameNames.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          data.gameNames[i],
                          style: const TextStyle(
                            fontSize: 12,
                            color: DmColors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${i < data.gameScores.length ? data.gameScores[i] : 0} / 20',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: DmColors.accentBright,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Can you beat my score today?',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DmColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
