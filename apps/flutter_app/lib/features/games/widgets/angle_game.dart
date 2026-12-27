import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

/// 6. ANGLE — Estimate the angle between two rays across varied orientations.
class AngleGame extends StatefulWidget {
  const AngleGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<AngleGame> createState() => _AngleGameState();
}

class _AngleGameState extends State<AngleGame> {
  late final SeededRng _rng;
  late final int _totalRounds;
  final Stopwatch _totalClock = Stopwatch();

  int _round = 0;
  double _baseOrientationDeg = 0;
  double _targetAngleDeg = 90;
  double _guessDeg = 90;
  bool _revealed = false;
  bool _done = false;
  final List<double> _errors = [];

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    _totalRounds = GameMath.cfgInt(widget.game.config, 'rounds', 5);
    _totalClock.start();
    _nextRound();
  }

  void _nextRound() {
    _baseOrientationDeg = _rng.nextDoubleRange(0, 360);
    _targetAngleDeg = _rng.nextRange(20, 165).toDouble();
    _guessDeg = 90;
    setState(() => _revealed = false);
  }

  void _submit() {
    final err = (_guessDeg - _targetAngleDeg).abs();
    _errors.add(err);
    _round += 1;
    final done = _round >= _totalRounds;
    if (done) _totalClock.stop();
    setState(() {
      _revealed = true;
      _done = done;
    });
  }

  double get _avgError =>
      _errors.isEmpty ? 0 : _errors.reduce((a, b) => a + b) / _errors.length;

  int get _score => (20.0 * (1.0 - _avgError / 25.0)).round().clamp(0, 20);

  void _finish() {
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: _score,
        durationMs: _totalClock.elapsedMilliseconds.clamp(1100, 90000),
        evidence: {
          'avg_error_deg': double.parse(_avgError.toStringAsFixed(2)),
          'rounds': _totalRounds,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lastErr = _errors.isEmpty ? 0.0 : _errors.last;
    return Padding(
      padding: const EdgeInsets.all(DmSpacing.lg),
      child: Column(
        children: [
          Text(
            _done
                ? 'Avg error ${_avgError.toStringAsFixed(1)}°  ·  $_score / 20'
                : (_revealed
                    ? 'Actual: ${_targetAngleDeg.round()}°  ·  Error: ${lastErr.toStringAsFixed(1)}°'
                    : 'Estimate the angle (Round ${_round + 1}/$_totalRounds)'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DmColors.accentBright,
            ),
          ),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _AnglePainter(
                baseDeg: _baseOrientationDeg,
                angleDeg: _targetAngleDeg,
              ),
            ),
          ),
          Text(
            '${_guessDeg.round()}°',
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: DmColors.textPrimary,
            ),
          ),
          Slider(
            value: _guessDeg,
            min: 5,
            max: 180,
            activeColor: DmColors.accent,
            onChanged: _revealed
                ? null
                : (v) => setState(() => _guessDeg = v),
          ),
          const SizedBox(height: DmSpacing.sm),
          if (!_revealed)
            DmButton(
              label: 'Lock Angle',
              expand: true,
              onPressed: _submit,
            )
          else
            DmButton(
              label: _done ? 'Continue ($_score / 20)' : 'Next Round',
              expand: true,
              onPressed: _done ? _finish : _nextRound,
            ),
        ],
      ),
    );
  }
}

class _AnglePainter extends CustomPainter {
  _AnglePainter({required this.baseDeg, required this.angleDeg});

  final double baseDeg;
  final double angleDeg;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.36;
    final a1 = baseDeg * math.pi / 180;
    final a2 = (baseDeg + angleDeg) * math.pi / 180;

    final p1 = Offset(c.dx + math.cos(a1) * r, c.dy + math.sin(a1) * r);
    final p2 = Offset(c.dx + math.cos(a2) * r, c.dy + math.sin(a2) * r);

    final rayPaint = Paint()
      ..color = DmColors.textPrimary
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(c, p1, rayPaint);
    canvas.drawLine(c, p2, rayPaint);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.28),
      a1,
      angleDeg * math.pi / 180,
      false,
      Paint()
        ..color = DmColors.accentBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    canvas.drawCircle(c, 5, Paint()..color = DmColors.accent);
  }

  @override
  bool shouldRepaint(covariant _AnglePainter oldDelegate) => true;
}
