import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

/// 10. MENTAL ROTATION — Identify the one rotated copy of an asymmetric shape
/// among mirrored and structurally altered distractors.
class MentalRotationGame extends StatefulWidget {
  const MentalRotationGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<MentalRotationGame> createState() => _MentalRotationGameState();
}

class _Candidate {
  _Candidate({
    required this.cells,
    required this.rotationDeg,
    required this.isCorrect,
  });

  final List<Offset> cells;
  final double rotationDeg;
  final bool isCorrect;
}

class _MentalRotationGameState extends State<MentalRotationGame> {
  static const _baseShapes = [
    [Offset(0, 0), Offset(0, 1), Offset(0, 2), Offset(1, 2), Offset(1, 3)],
    [Offset(0, 0), Offset(1, 0), Offset(1, 1), Offset(1, 2), Offset(2, 2)],
    [Offset(0, 0), Offset(0, 1), Offset(1, 1), Offset(2, 1), Offset(2, 0)],
    [Offset(0, 1), Offset(1, 0), Offset(1, 1), Offset(1, 2), Offset(2, 2)],
    [Offset(0, 0), Offset(0, 1), Offset(0, 2), Offset(1, 0), Offset(2, 1)],
  ];

  late final SeededRng _rng;
  late final int _totalRounds;
  final Stopwatch _totalClock = Stopwatch();

  int _round = 0;
  int _correct = 0;
  bool _done = false;
  late List<Offset> _reference;
  late List<_Candidate> _candidates;
  int? _picked;

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    _totalRounds = GameMath.cfgInt(widget.game.config, 'rounds', 5);
    _totalClock.start();
    _buildRound();
  }

  void _buildRound() {
    _reference = _baseShapes[_rng.nextRange(0, _baseShapes.length - 1)];
    final mirrored = _reference.map((p) => Offset(-p.dx, p.dy)).toList();
    final altered = [..._reference];
    altered[altered.length - 1] =
        Offset(altered.last.dx + 1, altered.last.dy + 1);
    final altered2 = [...mirrored];
    altered2[0] = Offset(altered2.first.dx, altered2.first.dy + 1);

    final angles = [90.0, 180.0, 270.0];
    _candidates = [
      _Candidate(
        cells: _reference,
        rotationDeg: angles[_rng.nextRange(0, 2)],
        isCorrect: true,
      ),
      _Candidate(
        cells: mirrored,
        rotationDeg: angles[_rng.nextRange(0, 2)],
        isCorrect: false,
      ),
      _Candidate(
        cells: altered,
        rotationDeg: angles[_rng.nextRange(0, 2)],
        isCorrect: false,
      ),
      _Candidate(
        cells: altered2,
        rotationDeg: angles[_rng.nextRange(0, 2)],
        isCorrect: false,
      ),
    ];
    _rng.shuffle(_candidates);
    setState(() => _picked = null);
  }

  void _pick(int idx) {
    if (_picked != null || _done) return;
    if (_candidates[idx].isCorrect) _correct += 1;
    _round += 1;
    final done = _round >= _totalRounds;
    if (done) _totalClock.stop();
    setState(() {
      _picked = idx;
      _done = done;
    });
  }

  void _finish() {
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: GameMath.scoreFromRatio(_correct / _totalRounds),
        durationMs: _totalClock.elapsedMilliseconds.clamp(1600, 90000),
        evidence: {
          'correct': _correct,
          'total': _totalRounds,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = GameMath.scoreFromRatio(_correct / _totalRounds);
    return Padding(
      padding: const EdgeInsets.all(DmSpacing.lg),
      child: Column(
        children: [
          Text(
            _done
                ? '$_correct / $_totalRounds correct  ·  $score / 20'
                : 'Pick the rotated match (Round ${_round + 1}/$_totalRounds)',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DmColors.accentBright,
            ),
          ),
          const SizedBox(height: DmSpacing.md),
          SizedBox(
            height: 92,
            width: 92,
            child: CustomPaint(
              painter: _ShapePainter(
                cells: _reference,
                rotationDeg: 0,
                color: DmColors.accentBright,
              ),
            ),
          ),
          const SizedBox(height: DmSpacing.md),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: DmSpacing.md,
                mainAxisSpacing: DmSpacing.md,
              ),
              itemCount: _candidates.length,
              itemBuilder: (context, i) {
                final c = _candidates[i];
                Color border = DmColors.border;
                if (_picked != null) {
                  if (c.isCorrect) {
                    border = DmColors.success;
                  } else if (_picked == i) {
                    border = DmColors.danger;
                  }
                }
                return GestureDetector(
                  onTap: () => _pick(i),
                  child: Container(
                    padding: const EdgeInsets.all(DmSpacing.md),
                    decoration: BoxDecoration(
                      color: DmColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(DmRadius.md),
                      border: Border.all(color: border, width: 1.5),
                    ),
                    child: CustomPaint(
                      painter: _ShapePainter(
                        cells: c.cells,
                        rotationDeg: c.rotationDeg,
                        color: DmColors.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_picked != null)
            DmButton(
              label: _done ? 'Continue ($score / 20)' : 'Next Round',
              expand: true,
              onPressed: _done ? _finish : _buildRound,
            ),
        ],
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter({
    required this.cells,
    required this.rotationDeg,
    required this.color,
  });

  final List<Offset> cells;
  final double rotationDeg;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (cells.isEmpty) return;
    var minX = cells.first.dx;
    var maxX = cells.first.dx;
    var minY = cells.first.dy;
    var maxY = cells.first.dy;
    for (final p in cells) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    final cx = (minX + maxX) / 2;
    final cy = (minY + maxY) / 2;
    final cellSize = size.shortestSide / 5.2;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(rotationDeg * math.pi / 180);

    final paint = Paint()..color = color;
    for (final p in cells) {
      final rect = Rect.fromCenter(
        center: Offset((p.dx - cx) * cellSize, (p.dy - cy) * cellSize),
        width: cellSize * 0.88,
        height: cellSize * 0.88,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShapePainter oldDelegate) => true;
}
