import 'dart:async';

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

enum _ReflexPhase { waiting, signal, feedback, falseStart, done }

/// 2. REFLEX TAP — Seeded random delays, monotonic reaction timing,
/// false-start penalties, median aggregation across multiple rounds.
class ReflexTapGame extends StatefulWidget {
  const ReflexTapGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<ReflexTapGame> createState() => _ReflexTapGameState();
}

class _ReflexTapGameState extends State<ReflexTapGame> {
  late final SeededRng _rng;
  late final int _totalRounds;
  Timer? _delayTimer;
  Timer? _feedbackTimer;
  final Stopwatch _signalClock = Stopwatch();
  final Stopwatch _totalClock = Stopwatch();

  _ReflexPhase _phase = _ReflexPhase.waiting;
  int _round = 0;
  int _falseStarts = 0;
  final List<double> _reactionsMs = [];
  double? _lastReactionMs;

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    _totalRounds = GameMath.cfgInt(widget.game.config, 'rounds', 5);
    _totalClock.start();
    _startRound();
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _feedbackTimer?.cancel();
    super.dispose();
  }

  void _startRound() {
    _delayTimer?.cancel();
    _feedbackTimer?.cancel();
    _signalClock.reset();
    final delayMs = _rng.nextRange(1100, 3200);
    setState(() => _phase = _ReflexPhase.waiting);
    _delayTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      _signalClock
        ..reset()
        ..start();
      setState(() => _phase = _ReflexPhase.signal);
    });
  }

  void _handleTap() {
    if (_phase == _ReflexPhase.done) return;

    if (_phase == _ReflexPhase.waiting) {
      _delayTimer?.cancel();
      _falseStarts += 1;
      setState(() => _phase = _ReflexPhase.falseStart);
      _feedbackTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        _startRound();
      });
      return;
    }

    if (_phase == _ReflexPhase.signal) {
      _signalClock.stop();
      final ms = _signalClock.elapsedMicroseconds / 1000.0;
      _reactionsMs.add(ms);
      _lastReactionMs = ms;
      _round += 1;

      if (_round >= _totalRounds) {
        _totalClock.stop();
        setState(() => _phase = _ReflexPhase.done);
      } else {
        setState(() => _phase = _ReflexPhase.feedback);
        _feedbackTimer = Timer(const Duration(milliseconds: 800), () {
          if (!mounted) return;
          _startRound();
        });
      }
    }
  }

  int get _computedScore {
    final medianMs = GameMath.median(_reactionsMs);
    final raw = 20.0 * (1.0 - (medianMs - 200.0) / 500.0) - _falseStarts * 2.0;
    return raw.round().clamp(0, 20);
  }

  void _finish() {
    final medianMs = GameMath.median(_reactionsMs);
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: _computedScore,
        durationMs: _totalClock.elapsedMilliseconds.clamp(700, 60000),
        evidence: {
          'avg_reaction_ms': double.parse(medianMs.toStringAsFixed(1)),
          'median_reaction_ms': double.parse(medianMs.toStringAsFixed(1)),
          'false_starts': _falseStarts,
          'rounds': _totalRounds,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final medianMs = GameMath.median(_reactionsMs);

    Color bg;
    String headline;
    String sub;

    switch (_phase) {
      case _ReflexPhase.waiting:
        bg = DmColors.surface;
        headline = 'Wait...';
        sub = 'Round ${_round + 1} of $_totalRounds  ·  False starts: $_falseStarts';
      case _ReflexPhase.signal:
        bg = DmColors.accent;
        headline = 'TAP NOW';
        sub = 'As fast as you can';
      case _ReflexPhase.falseStart:
        bg = DmColors.dangerMuted;
        headline = 'Too early';
        sub = 'False start (-2 pts). Resetting...';
      case _ReflexPhase.feedback:
        bg = DmColors.surfaceElevated;
        headline = '${_lastReactionMs?.round() ?? 0} ms';
        sub = 'Round $_round of $_totalRounds complete';
      case _ReflexPhase.done:
        bg = DmColors.surface;
        headline = '${medianMs.round()} ms median';
        sub = 'False starts: $_falseStarts  ·  Score: $_computedScore / 20';
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _handleTap(),
      child: AnimatedContainer(
        duration: DmDurations.fast,
        color: bg,
        padding: const EdgeInsets.all(DmSpacing.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              headline,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: _phase == _ReflexPhase.signal ? 40 : 32,
                fontWeight: FontWeight.w700,
                color: _phase == _ReflexPhase.falseStart
                    ? DmColors.danger
                    : DmColors.textPrimary,
              ),
            ),
            const SizedBox(height: DmSpacing.sm),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: const TextStyle(color: DmColors.textSecondary, fontSize: 14),
            ),
            if (_phase == _ReflexPhase.done) ...[
              const SizedBox(height: DmSpacing.xxl),
              DmButton(
                label: 'Continue ($_computedScore / 20)',
                expand: true,
                onPressed: _finish,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
