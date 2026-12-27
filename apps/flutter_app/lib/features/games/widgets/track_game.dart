import 'dart:async';
import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

enum _TrackPhase { highlight, moving, select, done }

class _Ball {
  _Ball({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.isTarget,
  });

  double x;
  double y;
  double vx;
  double vy;
  final bool isTarget;
}

/// 5. TRACK — Highlight target balls, animate frame-rate independently in a
/// bounded arena, stop, and let the player pick the original targets.
class TrackGame extends StatefulWidget {
  const TrackGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<TrackGame> createState() => _TrackGameState();
}

class _TrackGameState extends State<TrackGame>
    with SingleTickerProviderStateMixin {
  late final SeededRng _rng;
  late final int _targetCount;
  late final int _decoyCount;
  late final AnimationController _ticker;
  Timer? _phaseTimer;
  final Stopwatch _totalClock = Stopwatch();
  Duration _lastTick = Duration.zero;

  final List<_Ball> _balls = [];
  final Set<int> _selected = {};
  _TrackPhase _phase = _TrackPhase.highlight;

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    _targetCount = GameMath.cfgInt(widget.game.config, 'targets', 3);
    _decoyCount = GameMath.cfgInt(widget.game.config, 'decoys', 6);
    _initBalls();

    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..addListener(_stepPhysics);

    _totalClock.start();
    _phaseTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      _lastTick = Duration.zero;
      setState(() => _phase = _TrackPhase.moving);
      _ticker.forward();
      _phaseTimer = Timer(const Duration(milliseconds: 5000), () {
        if (!mounted) return;
        _ticker.stop();
        setState(() => _phase = _TrackPhase.select);
      });
    });
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _initBalls() {
    final total = _targetCount + _decoyCount;
    for (var i = 0; i < total; i++) {
      final angle = _rng.nextDoubleRange(0, math.pi * 2);
      final speed = _rng.nextDoubleRange(0.22, 0.34);
      _balls.add(
        _Ball(
          x: _rng.nextDoubleRange(0.14, 0.86),
          y: _rng.nextDoubleRange(0.18, 0.82),
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed,
          isTarget: i < _targetCount,
        ),
      );
    }
  }

  void _stepPhysics() {
    if (_phase != _TrackPhase.moving) return;
    final now = _ticker.lastElapsedDuration ?? Duration.zero;
    final dt = ((now - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = now;

    const pad = 0.06;
    for (final b in _balls) {
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      if (b.x < pad) {
        b.x = pad;
        b.vx = b.vx.abs();
      } else if (b.x > 1 - pad) {
        b.x = 1 - pad;
        b.vx = -b.vx.abs();
      }
      if (b.y < pad + 0.06) {
        b.y = pad + 0.06;
        b.vy = b.vy.abs();
      } else if (b.y > 1 - pad) {
        b.y = 1 - pad;
        b.vy = -b.vy.abs();
      }
    }
    setState(() {});
  }

  void _handleTap(Offset local, Size size) {
    if (_phase != _TrackPhase.select) return;
    final nx = local.dx / size.width;
    final ny = local.dy / size.height;

    var closest = -1;
    var bestDist = 0.08;
    for (var i = 0; i < _balls.length; i++) {
      final d = GameMath.distance(nx, ny, _balls[i].x, _balls[i].y);
      if (d < bestDist) {
        bestDist = d;
        closest = i;
      }
    }
    if (closest < 0) return;

    setState(() {
      if (_selected.contains(closest)) {
        _selected.remove(closest);
      } else if (_selected.length < _targetCount) {
        _selected.add(closest);
      }
    });
  }

  void _submit() {
    _totalClock.stop();
    setState(() => _phase = _TrackPhase.done);
  }

  int get _hits => _selected.where((i) => _balls[i].isTarget).length;
  int get _wrong => _selected.where((i) => !_balls[i].isTarget).length;
  double get _accuracy =>
      GameMath.clamp01((_hits - _wrong * 0.5) / _targetCount);

  void _finish() {
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: GameMath.scoreFromRatio(_accuracy),
        durationMs: _totalClock.elapsedMilliseconds.clamp(2600, 90000),
        evidence: {
          'accuracy': double.parse(_accuracy.toStringAsFixed(4)),
          'correct': _hits,
          'wrong': _wrong,
          'total': _targetCount,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = GameMath.scoreFromRatio(_accuracy);
    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _handleTap(d.localPosition, size),
              child: CustomPaint(
                size: size,
                painter: _TrackPainter(
                  balls: _balls,
                  selected: _selected,
                  phase: _phase,
                ),
              ),
            );
          },
        ),
        Positioned(
          top: 14,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: Text(
              switch (_phase) {
                _TrackPhase.highlight => 'Remember the $_targetCount highlighted balls',
                _TrackPhase.moving => 'Track them...',
                _TrackPhase.select =>
                  'Select $_targetCount balls (${_selected.length}/$_targetCount)',
                _TrackPhase.done => '$_hits / $_targetCount correct  ·  $score / 20',
              },
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: DmColors.accentBright,
              ),
            ),
          ),
        ),
        if (_phase == _TrackPhase.select && _selected.length == _targetCount)
          Positioned(
            left: 20,
            right: 20,
            bottom: 16,
            child: DmButton(
              label: 'Lock Selection',
              expand: true,
              onPressed: _submit,
            ),
          ),
        if (_phase == _TrackPhase.done)
          Positioned(
            left: 20,
            right: 20,
            bottom: 16,
            child: DmButton(
              label: 'Continue ($score / 20)',
              expand: true,
              onPressed: _finish,
            ),
          ),
      ],
    );
  }
}

class _TrackPainter extends CustomPainter {
  _TrackPainter({
    required this.balls,
    required this.selected,
    required this.phase,
  });

  final List<_Ball> balls;
  final Set<int> selected;
  final _TrackPhase phase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * 0.048;
    for (var i = 0; i < balls.length; i++) {
      final b = balls[i];
      final center = Offset(b.x * size.width, b.y * size.height);
      final isSel = selected.contains(i);

      Color fill = DmColors.surfaceHover;
      Color border = DmColors.borderStrong;

      if (phase == _TrackPhase.highlight && b.isTarget) {
        fill = DmColors.accent;
        border = DmColors.accentBright;
      } else if (phase == _TrackPhase.select && isSel) {
        fill = DmColors.accentMuted;
        border = DmColors.accentBright;
      } else if (phase == _TrackPhase.done) {
        if (b.isTarget && isSel) {
          fill = DmColors.success;
          border = DmColors.success;
        } else if (b.isTarget) {
          fill = DmColors.accentMuted;
          border = DmColors.accentBright;
        } else if (isSel) {
          fill = DmColors.dangerMuted;
          border = DmColors.danger;
        }
      }

      canvas.drawCircle(center, r, Paint()..color = fill);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrackPainter oldDelegate) => true;
}
