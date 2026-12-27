import 'dart:async';
import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

enum _CountPhase { flash, guess, reveal, done }

/// 4. COUNT — Flash a seeded non-overlapping arrangement of dots briefly,
/// hide them, and score estimation accuracy across multiple rounds.
class CountGame extends StatefulWidget {
  const CountGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<CountGame> createState() => _CountGameState();
}

class _CountGameState extends State<CountGame> {
  late final SeededRng _rng;
  late final int _totalRounds;
  late final int _minItems;
  late final int _maxItems;
  final Stopwatch _totalClock = Stopwatch();
  Timer? _flashTimer;

  _CountPhase _phase = _CountPhase.flash;
  int _round = 0;
  int _targetCount = 10;
  int _guess = 10;
  List<Offset> _dots = const [];
  double _totalAccuracy = 0;

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    _totalRounds = GameMath.cfgInt(widget.game.config, 'rounds', 5);
    _minItems = GameMath.cfgInt(widget.game.config, 'min_items', 8);
    _maxItems = GameMath.cfgInt(widget.game.config, 'max_items', 26);
    _totalClock.start();
    _startRound();
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  void _startRound() {
    _flashTimer?.cancel();
    final count = _rng.nextRange(_minItems, _maxItems);
    final dots = <Offset>[];
    var guard = 0;
    while (dots.length < count && guard < 1200) {
      guard += 1;
      final candidate = Offset(
        _rng.nextDoubleRange(0.1, 0.9),
        _rng.nextDoubleRange(0.16, 0.84),
      );
      final ok = dots.every((d) => (d - candidate).distance >= 0.085);
      if (ok) dots.add(candidate);
    }

    _targetCount = dots.length;
    _dots = dots;
    _guess = ((_minItems + _maxItems) / 2).round();
    setState(() => _phase = _CountPhase.flash);

    final flashMs = math.max(900, 1500 - _round * 100);
    _flashTimer = Timer(Duration(milliseconds: flashMs), () {
      if (!mounted) return;
      setState(() => _phase = _CountPhase.guess);
    });
  }

  void _submitGuess() {
    final err = (_guess - _targetCount).abs();
    final roundAcc = GameMath.clamp01(1.0 - err / math.max(6, _targetCount * 0.5));
    _totalAccuracy += roundAcc;
    _round += 1;

    setState(() {
      _phase = _round >= _totalRounds ? _CountPhase.done : _CountPhase.reveal;
    });
    if (_phase == _CountPhase.done) {
      _totalClock.stop();
    }
  }

  double get _avgAccuracy => _round == 0 ? 0 : _totalAccuracy / _round;

  void _finish() {
    final score = GameMath.scoreFromRatio(_avgAccuracy);
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: score,
        durationMs: _totalClock.elapsedMilliseconds.clamp(1100, 90000),
        evidence: {
          'accuracy': double.parse(_avgAccuracy.toStringAsFixed(4)),
          'correct': score,
          'total': 20,
          'rounds': _totalRounds,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = GameMath.scoreFromRatio(_avgAccuracy);
    return Stack(
      children: [
        if (_phase == _CountPhase.flash || _phase == _CountPhase.reveal)
          Positioned.fill(
            child: CustomPaint(painter: _DotsPainter(dots: _dots)),
          ),
        Positioned(
          top: 14,
          left: 16,
          right: 16,
          child: Text(
            switch (_phase) {
              _CountPhase.flash => 'Count the dots (Round ${_round + 1}/$_totalRounds)',
              _CountPhase.guess => 'How many dots did you see?',
              _CountPhase.reveal => 'Actual: $_targetCount  ·  Your guess: $_guess',
              _CountPhase.done => 'Complete  ·  $score / 20',
            },
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DmColors.accentBright,
            ),
          ),
        ),
        if (_phase == _CountPhase.guess)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(DmSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$_guess',
                    style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w700,
                      color: DmColors.textPrimary,
                    ),
                  ),
                  Slider(
                    value: _guess.toDouble(),
                    min: 1,
                    max: (_maxItems + 6).toDouble(),
                    divisions: _maxItems + 5,
                    activeColor: DmColors.accent,
                    onChanged: (v) => setState(() => _guess = v.round()),
                  ),
                  const SizedBox(height: DmSpacing.md),
                  DmButton(
                    label: 'Submit Estimate',
                    expand: true,
                    onPressed: _submitGuess,
                  ),
                ],
              ),
            ),
          ),
        if (_phase == _CountPhase.reveal || _phase == _CountPhase.done)
          Positioned(
            left: 20,
            right: 20,
            bottom: 16,
            child: DmButton(
              label: _phase == _CountPhase.done
                  ? 'Continue ($score / 20)'
                  : 'Next Round',
              expand: true,
              onPressed: _phase == _CountPhase.done ? _finish : _startRound,
            ),
          ),
      ],
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter({required this.dots});

  final List<Offset> dots;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = DmColors.accentBright;
    for (final d in dots) {
      canvas.drawCircle(
        Offset(d.dx * size.width, d.dy * size.height),
        size.shortestSide * 0.025,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter oldDelegate) => true;
}
