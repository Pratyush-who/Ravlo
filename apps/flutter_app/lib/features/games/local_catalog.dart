import 'package:daily_mind/features/challenges/domain/mini_game.dart';

/// Bundled metadata for all 10 playable games so the app works immediately
/// offline even on a brand-new install before the backend responds.
const List<MiniGame> kBundledMiniGames = [
  MiniGame(
    id: 'local-perfect-circle',
    slug: 'perfect-circle',
    name: 'Perfect Circle',
    category: 'precision',
    description: 'Draw the most accurate freehand circle.',
    maxScore: 20,
    sortOrder: 1,
  ),
  MiniGame(
    id: 'local-reflex-tap',
    slug: 'reflex-tap',
    name: 'Reflex Tap',
    category: 'reaction',
    description: 'Tap the instant the screen flashes.',
    maxScore: 20,
    sortOrder: 2,
  ),
  MiniGame(
    id: 'local-blind-draw',
    slug: 'blind-draw',
    name: 'Blind Draw',
    category: 'memory',
    description: 'Memorize a path, then trace it blind.',
    maxScore: 20,
    sortOrder: 3,
  ),
  MiniGame(
    id: 'local-count',
    slug: 'count',
    name: 'Count',
    category: 'perception',
    description: 'Estimate the exact number of flashed dots.',
    maxScore: 20,
    sortOrder: 4,
  ),
  MiniGame(
    id: 'local-track',
    slug: 'track',
    name: 'Track',
    category: 'perception',
    description: 'Keep eyes on moving targets until they stop.',
    maxScore: 20,
    sortOrder: 5,
  ),
  MiniGame(
    id: 'local-angle',
    slug: 'angle',
    name: 'Angle',
    category: 'spatial',
    description: 'Estimate the angle between two rays.',
    maxScore: 20,
    sortOrder: 6,
  ),
  MiniGame(
    id: 'local-tempo',
    slug: 'tempo',
    name: 'Tempo',
    category: 'rhythm',
    description: 'Match the rhythm cadence after it fades.',
    maxScore: 20,
    sortOrder: 7,
  ),
  MiniGame(
    id: 'local-split',
    slug: 'split',
    name: 'Split',
    category: 'precision',
    description: 'Cut a line at its exact midpoint.',
    maxScore: 20,
    sortOrder: 8,
  ),
  MiniGame(
    id: 'local-color-sequence',
    slug: 'color-sequence',
    name: 'Color Sequence',
    category: 'memory',
    description: 'Replay the numbered color sequence in order.',
    maxScore: 20,
    sortOrder: 9,
  ),
  MiniGame(
    id: 'local-mental-rotation',
    slug: 'mental-rotation',
    name: 'Mental Rotation',
    category: 'spatial',
    description: 'Pick the rotated copy of the reference shape.',
    maxScore: 20,
    sortOrder: 10,
  ),
];

/// Returns 5 deterministic practice games for a UTC date without needing the network.
List<MiniGame> buildOfflinePracticeSet(String utcDate) {
  final seedBase = 'practice-$utcDate';
  final picks = [
    kBundledMiniGames[0], // Perfect Circle
    kBundledMiniGames[1], // Reflex Tap
    kBundledMiniGames[3], // Count
    kBundledMiniGames[5], // Angle
    kBundledMiniGames[9], // Mental Rotation
  ];
  return [
    for (var i = 0; i < picks.length; i++)
      MiniGame(
        id: picks[i].id,
        slug: picks[i].slug,
        name: picks[i].name,
        category: picks[i].category,
        description: picks[i].description,
        maxScore: picks[i].maxScore,
        position: i + 1,
        gameSeed: '$seedBase-${i + 1}',
        sortOrder: picks[i].sortOrder,
      ),
  ];
}
