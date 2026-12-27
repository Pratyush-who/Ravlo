import 'package:daily_mind/features/games/widgets/angle_game.dart';
import 'package:daily_mind/features/games/widgets/blind_draw_game.dart';
import 'package:daily_mind/features/games/widgets/color_sequence_game.dart';
import 'package:daily_mind/features/games/widgets/count_game.dart';
import 'package:daily_mind/features/games/widgets/mental_rotation_game.dart';
import 'package:daily_mind/features/games/widgets/perfect_circle_game.dart';
import 'package:daily_mind/features/games/widgets/reflex_tap_game.dart';
import 'package:daily_mind/features/games/widgets/split_game.dart';
import 'package:daily_mind/features/games/widgets/tempo_game.dart';
import 'package:daily_mind/features/games/widgets/track_game.dart';
import 'package:daily_mind/features/session/domain/game_host.dart';

/// Builds the complete registry containing all 10 playable Daily Mind mini-games.
GameHostRegistry buildDailyMindGameRegistry() {
  return GameHostRegistry(
    builders: {
      'perfect-circle': (ctx, game, seed, sound, onComplete) =>
          PerfectCircleGame(game: game, seed: seed, onComplete: onComplete),
      'reflex-tap': (ctx, game, seed, sound, onComplete) =>
          ReflexTapGame(game: game, seed: seed, onComplete: onComplete),
      'blind-draw': (ctx, game, seed, sound, onComplete) =>
          BlindDrawGame(game: game, seed: seed, onComplete: onComplete),
      'count': (ctx, game, seed, sound, onComplete) =>
          CountGame(game: game, seed: seed, onComplete: onComplete),
      'track': (ctx, game, seed, sound, onComplete) =>
          TrackGame(game: game, seed: seed, onComplete: onComplete),
      'angle': (ctx, game, seed, sound, onComplete) =>
          AngleGame(game: game, seed: seed, onComplete: onComplete),
      'tempo': (ctx, game, seed, sound, onComplete) =>
          TempoGame(game: game, seed: seed, onComplete: onComplete),
      'split': (ctx, game, seed, sound, onComplete) =>
          SplitGame(game: game, seed: seed, onComplete: onComplete),
      'color-sequence': (ctx, game, seed, sound, onComplete) =>
          ColorSequenceGame(game: game, seed: seed, onComplete: onComplete),
      'mental-rotation': (ctx, game, seed, sound, onComplete) =>
          MentalRotationGame(game: game, seed: seed, onComplete: onComplete),
    },
  );
}
