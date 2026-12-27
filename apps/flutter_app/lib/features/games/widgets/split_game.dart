import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

/// 8. SPLIT — Divide a line of varied length and orientation at its exact midpoint.
class SplitGame extends StatefulWidget {
  const SplitGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<SplitGame> createState() => _SplitGameState();
}

class _SplitGameState extends State<SplitGame> {
  late final SeededRng _rng;
  late final int _totalRounds;
  final Stopwatch _totalClock = Stopwatch();

  int _round = 0;
  double _ratio = 0.5;
  double _orientationRad = 0;
  double _halfLen = 0.34;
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
    _orientationRad = _rng.nextDoubleRange(-0.9, 0.9);
    _halfLen = _rng.nextDoubleRange(0.24, 0.38);
    _ratio = _rng.nextDoubleRange(0.18, 0.82);
    setState(() => _revealed = false);
  }

  void _submit() {
    final err = (_ratio - 0.5).abs();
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

  int get _score => (20.0 * (1.0 - _avgError / 0.25)).round().clamp(0, 20);

  void _finish() {
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: _score,
        durationMs: _totalClock.elapsedMilliseconds.clamp(1100, 90000),
        evidence: {
          'avg_ratio_error': double.parse(_avgError.toStringAsFixed(4)),
          'rounds': _totalRounds,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lastPct = _errors.isEmpty ? 0.0 : _errors.last * 100;
    return Padding(
      padding: const EdgeInsets.all(DmSpacing.lg),
      child: Column(
        children: [
          Text(
            _done
                ? 'Avg error ${(_avgError * 100).toStringAsFixed(1)}%  ·  $_score / 20'
                : (_revealed
                    ? 'Off by ${lastPct.toStringAsFixed(1)}% from midpoint'
                    : 'Place the cut at the exact center (${_round + 1}/$_totalRounds)'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DmColors.accentBright,
            ),
          ),
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _SplitPainter(
                ratio: _ratio,
                angle: _orientationRad,
                halfLen: _halfLen,
                showTrueMidpoint: _revealed,
              ),
            ),
          ),
          Slider(
            value: _ratio,
            min: 0.05,
            max: 0.95,
            activeColor: DmColors.accent,
            onChanged: _revealed ? null : (v) => setState(() => _ratio = v),
          ),
          const SizedBox(height: DmSpacing.sm),
          if (!_revealed)
            DmButton(
              label: 'Lock Split',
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

class _SplitPainter extends CustomPainter {
  _SplitPainter({
    required this.ratio,
    required this.angle,
    required this.halfLen,
    required this.showTrueMidpoint,
  });

  final double ratio;
  final double angle;
  final double halfLen;
  final bool showTrueMidpoint;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final len = size.shortestSide * halfLen;
    final dx = math.cos(angle) * len;
    final dy = math.sin(angle) * len;
    final p1 = Offset(c.dx - dx, c.dy - dy);
    final p2 = Offset(c.dx + dx, c.dy + dy);

    canvas.drawLine(
      p1,
      p2,
      Paint()
        ..color = DmColors.textPrimary
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    final cut = Offset(
      p1.dx + (p2.dx - p1.dx) * ratio,
      p1.dy + (p2.dy - p1.dy) * ratio,
    );
    final nx = -math.sin(angle) * 20;
    final ny = math.cos(angle) * 20;
    canvas.drawLine(
      Offset(cut.dx - nx, cut.dy - ny),
      Offset(cut.dx + nx, cut.dy + ny),
      Paint()
        ..color = DmColors.accentBright
        ..strokeWidth = 3,
    );

    if (showTrueMidpoint) {
      canvas.drawLine(
        Offset(c.dx - nx * 1.2, c.dy - ny * 1.2),
        Offset(c.dx + nx * 1.2, c.dy + ny * 1.2),
        Paint()
          ..color = DmColors.success
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SplitPainter oldDelegate) => true;
}
