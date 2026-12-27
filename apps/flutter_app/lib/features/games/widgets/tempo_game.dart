import 'dart:async';

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

enum _TempoPhase { listening, tapping, done }

/// 7. TEMPO — Visual rhythm pulses followed by player tap reproduction,
/// measured with a monotonic clock against the target inter-tap interval.
class TempoGame extends StatefulWidget {
  const TempoGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<TempoGame> createState() => _TempoGameState();
}

class _TempoGameState extends State<TempoGame> {
  late final SeededRng _rng;
  late final int _targetIntervalMs;
  late final int _totalTaps;
  Timer? _beatTimer;
  Timer? _flashOffTimer;
  final Stopwatch _tapClock = Stopwatch();
  final Stopwatch _totalClock = Stopwatch();

  _TempoPhase _phase = _TempoPhase.listening;
  bool _pulseOn = false;
  int _demoBeats = 0;
  final List<int> _tapTimestampsMs = [];

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    final bpmMin = GameMath.cfgInt(widget.game.config, 'bpm_min', 76);
    final bpmMax = GameMath.cfgInt(widget.game.config, 'bpm_max', 124);
    final bpm = _rng.nextRange(bpmMin, bpmMax);
    _targetIntervalMs = (60000 / bpm).round();
    _totalTaps = GameMath.cfgInt(widget.game.config, 'taps', 6);
    _totalClock.start();
    _playDemo();
  }

  @override
  void dispose() {
    _beatTimer?.cancel();
    _flashOffTimer?.cancel();
    super.dispose();
  }

  void _playDemo() {
    _demoBeats = 0;
    _triggerPulse();
    _beatTimer = Timer.periodic(
      Duration(milliseconds: _targetIntervalMs),
      (timer) {
        if (!mounted) return;
        _demoBeats += 1;
        if (_demoBeats >= 4) {
          timer.cancel();
          _tapClock
            ..reset()
            ..start();
          setState(() {
            _pulseOn = false;
            _phase = _TempoPhase.tapping;
          });
          return;
        }
        _triggerPulse();
      },
    );
  }

  void _triggerPulse() {
    _flashOffTimer?.cancel();
    setState(() => _pulseOn = true);
    _flashOffTimer = Timer(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _pulseOn = false);
    });
  }

  void _handleTap() {
    if (_phase != _TempoPhase.tapping) return;
    _triggerPulse();
    _tapTimestampsMs.add(_tapClock.elapsedMilliseconds);

    if (_tapTimestampsMs.length >= _totalTaps) {
      _tapClock.stop();
      _totalClock.stop();
      setState(() => _phase = _TempoPhase.done);
    } else {
      setState(() {});
    }
  }

  double get _avgTimingErrorMs {
    if (_tapTimestampsMs.length < 2) return 250;
    var sum = 0.0;
    var count = 0;
    for (var i = 1; i < _tapTimestampsMs.length; i++) {
      final interval = _tapTimestampsMs[i] - _tapTimestampsMs[i - 1];
      sum += (interval - _targetIntervalMs).abs();
      count += 1;
    }
    return sum / count;
  }

  int get _score =>
      (20.0 * (1.0 - _avgTimingErrorMs / 250.0)).round().clamp(0, 20);

  void _finish() {
    final errMs = _avgTimingErrorMs;
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: _score,
        durationMs: _totalClock.elapsedMilliseconds.clamp(2100, 90000),
        evidence: {
          'avg_timing_error_ms': double.parse(errMs.toStringAsFixed(1)),
          'target_interval_ms': _targetIntervalMs,
          'taps': _tapTimestampsMs.length,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _handleTap(),
      child: Padding(
        padding: const EdgeInsets.all(DmSpacing.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              switch (_phase) {
                _TempoPhase.listening => 'Watch the rhythm pulse...',
                _TempoPhase.tapping =>
                  'Tap in rhythm (${_tapTimestampsMs.length}/$_totalTaps)',
                _TempoPhase.done =>
                  'Avg error ${_avgTimingErrorMs.round()} ms  ·  $_score / 20',
              },
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: DmColors.accentBright,
              ),
            ),
            const SizedBox(height: DmSpacing.xxl),
            AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: _pulseOn ? 116 : 92,
              height: _pulseOn ? 116 : 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _pulseOn ? DmColors.accent : DmColors.surfaceElevated,
                border: Border.all(
                  color: _pulseOn ? DmColors.accentBright : DmColors.borderStrong,
                  width: 2.5,
                ),
              ),
              child: const Icon(
                Icons.graphic_eq_rounded,
                size: 36,
                color: DmColors.textPrimary,
              ),
            ),
            if (_phase == _TempoPhase.done) ...[
              const SizedBox(height: DmSpacing.xxl),
              DmButton(
                label: 'Continue ($_score / 20)',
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
