import 'dart:math' as math;

/// Deterministic PRNG seeded from a string (`game_seed`), ensuring identical
/// puzzles across Android, iOS, and Web for every UTC daily challenge.
class SeededRng {
  SeededRng(String seed) : _state = _hashSeed(seed);

  int _state;

  static int _hashSeed(String seed) {
    var h = 0x811c9dc5;
    for (var i = 0; i < seed.length; i++) {
      h ^= seed.codeUnitAt(i);
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h == 0 ? 0x6D2B79F5 : h;
  }

  /// Next uint32 value (Mulberry32).
  int nextInt32() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = ((t ^ (t >>> 15)) * (t | 1)) & 0xFFFFFFFF;
    t ^= (t + (((t ^ (t >>> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return (t ^ (t >>> 14)) & 0xFFFFFFFF;
  }

  /// Uniform double in [0, 1).
  double nextDouble() => nextInt32() / 4294967296.0;

  /// Integer in [min, max] inclusive.
  int nextRange(int min, int max) {
    if (max <= min) return min;
    return min + (nextDouble() * (max - min + 1)).floor().clamp(0, max - min);
  }

  /// Double in [min, max).
  double nextDoubleRange(double min, double max) =>
      min + nextDouble() * (max - min);

  /// Fisher-Yates shuffle using this deterministic RNG.
  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextRange(0, i);
      final tmp = items[i];
      items[i] = items[j];
      items[j] = tmp;
    }
  }
}

/// Shared math utilities for normalized coordinates and scoring.
abstract final class GameMath {
  static double clamp01(double v) => v.clamp(0.0, 1.0);

  static int scoreFromRatio(double ratio) =>
      (clamp01(ratio) * 20.0).round().clamp(0, 20);

  static double median(List<double> values) {
    if (values.isEmpty) return 0;
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2.0;
  }

  static double distance(double x1, double y1, double x2, double y2) =>
      math.sqrt((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1));

  static int cfgInt(Map<String, dynamic> cfg, String key, int fallback) {
    final v = cfg[key];
    if (v is num) return v.toInt();
    return fallback;
  }

  static double cfgDouble(
    Map<String, dynamic> cfg,
    String key,
    double fallback,
  ) {
    final v = cfg[key];
    if (v is num) return v.toDouble();
    return fallback;
  }
}
