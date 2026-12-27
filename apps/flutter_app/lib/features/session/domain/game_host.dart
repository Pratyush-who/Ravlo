import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:flutter/widgets.dart';

/// Result produced by a mini-game engine when the player finishes one round.
class GameCompletionPayload {
  const GameCompletionPayload({
    required this.gameId,
    required this.score,
    required this.durationMs,
    this.evidence = const {},
  });

  final String gameId;
  final int score;
  final int durationMs;
  final Map<String, dynamic> evidence;

  Map<String, dynamic> toJson() => {
        'game_id': gameId,
        'score': score,
        'duration_ms': durationMs,
        'evidence': evidence,
      };

  factory GameCompletionPayload.fromJson(Map<String, dynamic> json) {
    final ev = json['evidence'];
    return GameCompletionPayload(
      gameId: json['game_id'] as String,
      score: (json['score'] as num).toInt(),
      durationMs: (json['duration_ms'] as num).toInt(),
      evidence: ev is Map<String, dynamic> ? ev : const {},
    );
  }
}

/// Callback signature invoked by a mini-game engine upon completion.
typedef GameCompleteCallback = void Function(GameCompletionPayload payload);

/// Contract implemented by each mini-game engine so it can be mounted inside
/// the shared Game Playing screen without modifying the challenge flow.
typedef GameHostBuilder = Widget Function(
  BuildContext context,
  MiniGame game,
  String seed,
  bool soundEnabled,
  GameCompleteCallback onComplete,
);

/// Registry mapping game slugs (e.g. `perfect-circle`) to their engine builders.
/// No game mechanics are registered yet in this foundation build.
class GameHostRegistry {
  GameHostRegistry({Map<String, GameHostBuilder>? builders})
      : _builders = Map<String, GameHostBuilder>.from(builders ?? const {});

  final Map<String, GameHostBuilder> _builders;

  bool hasEngine(String slug) => _builders.containsKey(slug);

  GameHostBuilder? builderFor(String slug) => _builders[slug];

  void register(String slug, GameHostBuilder builder) {
    _builders[slug] = builder;
  }
}
