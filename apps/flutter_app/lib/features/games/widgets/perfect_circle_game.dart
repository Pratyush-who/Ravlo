import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

/// 1. PERFECT CIRCLE — One continuous gesture evaluated on roundness,
/// radius consistency, closure, and angular coverage.
class PerfectCircleGame extends StatefulWidget {
  const PerfectCircleGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<PerfectCircleGame> createState() => _PerfectCircleGameState();
}

class _PerfectCircleGameState extends State<PerfectCircleGame> {
  final List<Offset> _points = []; // Normalized 0..1 coordinates
  final Stopwatch _stopwatch = Stopwatch();
  bool _drawing = false;
  bool _done = false;
  String? _rejection;

  // Evaluated result
  int _score = 0;
  double _roundness = 0;
  double _closure = 0;
  double _coverage = 0;
  Offset? _fitCenter;
  double? _fitRadius;

  void _onPanStart(DragStartDetails d, Size size) {
    if (_done) return;
    _stopwatch
      ..reset()
      ..start();
    final n = _normalize(d.localPosition, size);
    setState(() {
      _drawing = true;
      _rejection = null;
      _points
        ..clear()
        ..add(n);
    });
  }

  void _onPanUpdate(DragUpdateDetails d, Size size) {
    if (!_drawing || _done) return;
    final n = _normalize(d.localPosition, size);
    if (_points.isEmpty || (n - _points.last).distance >= 0.008) {
      setState(() => _points.add(n));
    }
  }

  void _onPanEnd(DragEndDetails _) {
    if (!_drawing || _done) return;
    _drawing = false;
    _stopwatch.stop();
    _evaluate();
  }

  Offset _normalize(Offset p, Size size) => Offset(
        (p.dx / size.width).clamp(0.0, 1.0),
        (p.dy / size.height).clamp(0.0, 1.0),
      );

  void _evaluate() {
    if (_points.length < 18) {
      setState(() {
        _rejection = 'Draw a full circle in one smooth stroke.';
        _points.clear();
      });
      return;
    }

    var cx = 0.0;
    var cy = 0.0;
    for (final p in _points) {
      cx += p.dx;
      cy += p.dy;
    }
    cx /= _points.length;
    cy /= _points.length;

    final radii = _points
        .map((p) => GameMath.distance(p.dx, p.dy, cx, cy))
        .toList(growable: false);
    final meanR = radii.reduce((a, b) => a + b) / radii.length;
    if (meanR < 0.08) {
      setState(() {
        _rejection = 'Circle is too small. Use more of the canvas.';
        _points.clear();
      });
      return;
    }

    var variance = 0.0;
    for (final r in radii) {
      variance += (r - meanR) * (r - meanR);
    }
    final stdDev = math.sqrt(variance / radii.length);
    final radiusConsistency = GameMath.clamp01(1.0 - (stdDev / meanR) * 2.4);

    // Angular coverage across 24 buckets.
    final buckets = List<bool>.filled(24, false);
    for (final p in _points) {
      final angle = math.atan2(p.dy - cy, p.dx - cx) + math.pi;
      final idx = ((angle / (2 * math.pi)) * 24).floor().clamp(0, 23);
      buckets[idx] = true;
    }
    final filled = buckets.where((b) => b).length;
    final coverage = filled / 24.0;
    if (coverage < 0.65) {
      setState(() {
        _rejection = 'Incomplete arc. Close the circle all the way around.';
        _points.clear();
      });
      return;
    }

    final gap = (_points.first - _points.last).distance;
    final closure = GameMath.clamp01(1.0 - gap / (meanR * 1.4));

    final roundness = GameMath.clamp01(
      radiusConsistency * 0.65 + closure * 0.2 + coverage * 0.15,
    );
    final score = GameMath.scoreFromRatio(roundness);

    setState(() {
      _done = true;
      _fitCenter = Offset(cx, cy);
      _fitRadius = meanR;
      _roundness = roundness;
      _closure = closure;
      _coverage = coverage;
      _score = score;
    });
  }

  void _finish() {
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: _score,
        durationMs: _stopwatch.elapsedMilliseconds.clamp(900, 60000),
        evidence: {
          'roundness': double.parse(_roundness.toStringAsFixed(4)),
          'closure': double.parse(_closure.toStringAsFixed(4)),
          'coverage': double.parse(_coverage.toStringAsFixed(4)),
          'point_count': _points.length,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => _onPanStart(d, size),
              onPanUpdate: (d) => _onPanUpdate(d, size),
              onPanEnd: _onPanEnd,
              child: CustomPaint(
                size: size,
                painter: _CirclePainter(
                  points: _points,
                  fitCenter: _fitCenter,
                  fitRadius: _fitRadius,
                ),
              ),
            );
          },
        ),
        Positioned(
          left: 16,
          right: 16,
          top: 14,
          child: IgnorePointer(
            child: Text(
              _done
                  ? 'Roundness ${(_roundness * 100).toStringAsFixed(1)}%  ·  $_score / 20'
                  : (_rejection ?? 'Draw a circle in one continuous stroke'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _rejection != null
                    ? DmColors.warning
                    : (_done ? DmColors.accentBright : DmColors.textSecondary),
              ),
            ),
          ),
        ),
        if (_done)
          Positioned(
            left: 20,
            right: 20,
            bottom: 16,
            child: DmButton(
              label: 'Continue ($_score / 20)',
              expand: true,
              onPressed: _finish,
            ),
          ),
      ],
    );
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter({
    required this.points,
    this.fitCenter,
    this.fitRadius,
  });

  final List<Offset> points;
  final Offset? fitCenter;
  final double? fitRadius;

  @override
  void paint(Canvas canvas, Size size) {
    // Center guide dot.
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, 4, Paint()..color = DmColors.borderStrong);

    if (fitCenter != null && fitRadius != null) {
      final refPaint = Paint()
        ..color = DmColors.success.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(
        Offset(fitCenter!.dx * size.width, fitCenter!.dy * size.height),
        fitRadius! * size.shortestSide,
        refPaint,
      );
    }

    if (points.length >= 2) {
      final path = Path()
        ..moveTo(points.first.dx * size.width, points.first.dy * size.height);
      for (var i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx * size.width, points[i].dy * size.height);
      }
      final paint = Paint()
        ..color = DmColors.accentBright
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3.5;
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CirclePainter oldDelegate) => true;
}
