import 'dart:async';
import 'dart:math' as math;

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

enum _BlindPhase { study, draw, reveal, done }

/// 3. BLIND DRAW — Study a geometric path, then redraw it blindly
/// (no stroke preview while drawing). Reveals both paths afterward.
class BlindDrawGame extends StatefulWidget {
  const BlindDrawGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<BlindDrawGame> createState() => _BlindDrawGameState();
}

class _BlindDrawGameState extends State<BlindDrawGame> {
  late final SeededRng _rng;
  late final int _totalRounds;
  late final int _previewMs;
  final Stopwatch _totalClock = Stopwatch();
  Timer? _studyTimer;

  _BlindPhase _phase = _BlindPhase.study;
  int _round = 0;
  List<Offset> _targetPath = const [];
  final List<Offset> _drawnPath = [];
  final List<double> _similarities = [];
  double _lastSimilarity = 0;

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    _totalRounds = 3;
    _previewMs = GameMath.cfgInt(widget.game.config, 'preview_ms', 2200);
    _totalClock.start();
    _prepareRound();
  }

  @override
  void dispose() {
    _studyTimer?.cancel();
    super.dispose();
  }

  void _prepareRound() {
    _studyTimer?.cancel();
    final vertices = 3 + _round; // Progressive complexity: 3, 4, 5 segments
    final pts = <Offset>[];
    for (var i = 0; i <= vertices; i++) {
      pts.add(
        Offset(
          _rng.nextDoubleRange(0.16, 0.84),
          _rng.nextDoubleRange(0.18, 0.82),
        ),
      );
    }
    _targetPath = _resample(pts, 32);
    _drawnPath.clear();
    setState(() => _phase = _BlindPhase.study);

    _studyTimer = Timer(Duration(milliseconds: _previewMs), () {
      if (!mounted) return;
      setState(() => _phase = _BlindPhase.draw);
    });
  }

  Offset _norm(Offset p, Size size) => Offset(
        (p.dx / size.width).clamp(0.0, 1.0),
        (p.dy / size.height).clamp(0.0, 1.0),
      );

  void _onPanStart(DragStartDetails d, Size size) {
    if (_phase != _BlindPhase.draw) return;
    _drawnPath
      ..clear()
      ..add(_norm(d.localPosition, size));
  }

  void _onPanUpdate(DragUpdateDetails d, Size size) {
    if (_phase != _BlindPhase.draw) return;
    final n = _norm(d.localPosition, size);
    if (_drawnPath.isEmpty || (n - _drawnPath.last).distance >= 0.01) {
      _drawnPath.add(n);
    }
  }

  void _onPanEnd(DragEndDetails _) {
    if (_phase != _BlindPhase.draw || _drawnPath.length < 4) return;
    final sampled = _resample(_drawnPath, 32);
    var errFwd = 0.0;
    var errRev = 0.0;
    for (var i = 0; i < 32; i++) {
      errFwd += (_targetPath[i] - sampled[i]).distance;
      errRev += (_targetPath[i] - sampled[31 - i]).distance;
    }
    final avgErr = math.min(errFwd, errRev) / 32.0;
    final sim = GameMath.clamp01(1.0 - avgErr / 0.35);
    _similarities.add(sim);
    _lastSimilarity = sim;
    _round += 1;

    setState(() {
      _phase = _round >= _totalRounds ? _BlindPhase.done : _BlindPhase.reveal;
    });
    if (_phase == _BlindPhase.done) {
      _totalClock.stop();
    }
  }

  List<Offset> _resample(List<Offset> src, int count) {
    if (src.length < 2) return List.filled(count, src.first);
    var totalLen = 0.0;
    for (var i = 1; i < src.length; i++) {
      totalLen += (src[i] - src[i - 1]).distance;
    }
    if (totalLen <= 1e-6) return List.filled(count, src.first);

    final out = <Offset>[src.first];
    final step = totalLen / (count - 1);
    var dist = 0.0;
    var segIdx = 1;
    var prev = src.first;

    while (out.length < count && segIdx < src.length) {
      final curr = src[segIdx];
      final d = (curr - prev).distance;
      if (dist + d >= step) {
        final t = (step - dist) / d;
        final np = Offset(
          prev.dx + t * (curr.dx - prev.dx),
          prev.dy + t * (curr.dy - prev.dy),
        );
        out.add(np);
        prev = np;
        dist = 0;
      } else {
        dist += d;
        prev = curr;
        segIdx += 1;
      }
    }
    while (out.length < count) {
      out.add(src.last);
    }
    return out;
  }

  double get _avgSimilarity => _similarities.isEmpty
      ? 0
      : _similarities.reduce((a, b) => a + b) / _similarities.length;

  void _finish() {
    final sim = _avgSimilarity;
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: GameMath.scoreFromRatio(sim),
        durationMs: _totalClock.elapsedMilliseconds.clamp(1100, 90000),
        evidence: {
          'path_similarity': double.parse(sim.toStringAsFixed(4)),
          'rounds': _totalRounds,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showTarget = _phase != _BlindPhase.draw;
    final showDrawn = _phase == _BlindPhase.reveal || _phase == _BlindPhase.done;
    final score = GameMath.scoreFromRatio(_avgSimilarity);

    final label = switch (_phase) {
      _BlindPhase.study => 'Memorize the path (Round ${_round + 1}/$_totalRounds)',
      _BlindPhase.draw => 'Draw it from memory (stroke hidden)',
      _BlindPhase.reveal =>
        'Similarity ${(_lastSimilarity * 100).round()}%',
      _BlindPhase.done =>
        'Average ${(_avgSimilarity * 100).round()}%  ·  $score / 20',
    };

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
                painter: _BlindDrawPainter(
                  target: showTarget ? _targetPath : const [],
                  drawn: showDrawn ? _drawnPath : const [],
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
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: DmColors.accentBright,
              ),
            ),
          ),
        ),
        if (_phase == _BlindPhase.reveal || _phase == _BlindPhase.done)
          Positioned(
            left: 20,
            right: 20,
            bottom: 16,
            child: DmButton(
              label: _phase == _BlindPhase.done
                  ? 'Continue ($score / 20)'
                  : 'Next Round',
              expand: true,
              onPressed: _phase == _BlindPhase.done ? _finish : _prepareRound,
            ),
          ),
      ],
    );
  }
}

class _BlindDrawPainter extends CustomPainter {
  _BlindDrawPainter({required this.target, required this.drawn});

  final List<Offset> target;
  final List<Offset> drawn;

  @override
  void paint(Canvas canvas, Size size) {
    _stroke(canvas, size, target, DmColors.accentBright, 3.5);
    _stroke(canvas, size, drawn, DmColors.success, 3.0);
  }

  void _stroke(
    Canvas canvas,
    Size size,
    List<Offset> pts,
    Color color,
    double width,
  ) {
    if (pts.length < 2) return;
    final path = Path()
      ..moveTo(pts.first.dx * size.width, pts.first.dy * size.height);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * size.width, pts[i].dy * size.height);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(covariant _BlindDrawPainter oldDelegate) => true;
}
