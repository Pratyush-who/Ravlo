import 'dart:async';

import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:daily_mind/features/games/seeded_rng.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';
import 'package:flutter/material.dart';

enum _SeqPhase { showing, input, done }

/// 9. COLOR SEQUENCE — 8 distinguishable balls with accessible markers.
/// Plays a seeded sequence and awards partial credit for ordered matches.
class ColorSequenceGame extends StatefulWidget {
  const ColorSequenceGame({
    required this.game,
    required this.seed,
    required this.onComplete,
    super.key,
  });

  final MiniGame game;
  final String seed;
  final GameCompleteCallback onComplete;

  @override
  State<ColorSequenceGame> createState() => _ColorSequenceGameState();
}

class _ColorSequenceGameState extends State<ColorSequenceGame> {
  static const _palette = [
    (color: Color(0xFF2B7FFF), mark: '1'),
    (color: Color(0xFF22C58B), mark: '2'),
    (color: Color(0xFFF5B041), mark: '3'),
    (color: Color(0xFFEF5A6F), mark: '4'),
    (color: Color(0xFF8B5CF6), mark: '5'),
    (color: Color(0xFF06B6D4), mark: '6'),
    (color: Color(0xFFF97316), mark: '7'),
    (color: Color(0xFFEC4899), mark: '8'),
  ];

  late final SeededRng _rng;
  late final List<int> _sequence;
  final List<int> _userInput = [];
  final Stopwatch _totalClock = Stopwatch();
  Timer? _seqTimer;

  _SeqPhase _phase = _SeqPhase.showing;
  int? _litIndex;

  @override
  void initState() {
    super.initState();
    _rng = SeededRng(widget.seed);
    final length = GameMath.cfgInt(widget.game.config, 'start_length', 6)
        .clamp(4, 10);
    _sequence = List.generate(length, (_) => _rng.nextRange(0, 7));
    _totalClock.start();
    _playSequence();
  }

  @override
  void dispose() {
    _seqTimer?.cancel();
    super.dispose();
  }

  void _playSequence() {
    var step = 0;
    _seqTimer = Timer.periodic(const Duration(milliseconds: 620), (timer) {
      if (!mounted) return;
      if (step >= _sequence.length) {
        timer.cancel();
        setState(() {
          _litIndex = null;
          _phase = _SeqPhase.input;
        });
        return;
      }
      setState(() => _litIndex = _sequence[step]);
      Future<void>.delayed(const Duration(milliseconds: 340), () {
        if (mounted && _phase == _SeqPhase.showing) {
          setState(() => _litIndex = null);
        }
      });
      step += 1;
    });
  }

  void _onTapBall(int idx) {
    if (_phase != _SeqPhase.input) return;
    _userInput.add(idx);
    setState(() => _litIndex = idx);
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _litIndex = null);
    });

    if (_userInput.length >= _sequence.length) {
      _totalClock.stop();
      setState(() => _phase = _SeqPhase.done);
    }
  }

  int get _correctCount {
    var hits = 0;
    for (var i = 0; i < _userInput.length && i < _sequence.length; i++) {
      if (_userInput[i] == _sequence[i]) hits += 1;
    }
    return hits;
  }

  void _finish() {
    final total = _sequence.length;
    final correct = _correctCount;
    widget.onComplete(
      GameCompletionPayload(
        gameId: widget.game.id,
        score: GameMath.scoreFromRatio(correct / total),
        durationMs: _totalClock.elapsedMilliseconds.clamp(1600, 90000),
        evidence: {
          'correct': correct,
          'total': total,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = GameMath.scoreFromRatio(_correctCount / _sequence.length);
    return Padding(
      padding: const EdgeInsets.all(DmSpacing.lg),
      child: Column(
        children: [
          Text(
            switch (_phase) {
              _SeqPhase.showing => 'Watch the sequence (${_sequence.length} steps)',
              _SeqPhase.input =>
                'Repeat order (${_userInput.length}/${_sequence.length})',
              _SeqPhase.done =>
                '$_correctCount / ${_sequence.length} matched  ·  $score / 20',
            },
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: DmColors.accentBright,
            ),
          ),
          const SizedBox(height: DmSpacing.xl),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: DmSpacing.md,
                mainAxisSpacing: DmSpacing.md,
              ),
              itemCount: _palette.length,
              itemBuilder: (context, i) {
                final item = _palette[i];
                final lit = _litIndex == i;
                return GestureDetector(
                  onTap: () => _onTapBall(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 110),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: lit
                          ? item.color
                          : item.color.withValues(alpha: 0.22),
                      border: Border.all(
                        color: lit
                            ? Colors.white
                            : item.color.withValues(alpha: 0.7),
                        width: lit ? 3 : 1.5,
                      ),
                    ),
                    child: Text(
                      item.mark,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: lit ? Colors.white : DmColors.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (_phase == _SeqPhase.done)
            DmButton(
              label: 'Continue ($score / 20)',
              expand: true,
              onPressed: _finish,
            ),
        ],
      ),
    );
  }
}
