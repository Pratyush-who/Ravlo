import 'package:flutter/material.dart';

/// Minimal, flat, high-contrast design tokens for Daily Mind.
/// No glows, no gradients, no decorative noise.
abstract final class DmColors {
  // Flat matte obsidian / charcoal surfaces
  static const Color bg = Color(0xFF0A0A0C);
  static const Color surface = Color(0xFF111114);
  static const Color surfaceElevated = Color(0xFF18181D);
  static const Color surfaceHover = Color(0xFF1F1F26);
  static const Color canvas = Color(0xFF0E0E12);

  // Hairline borders
  static const Color border = Color(0xFF23232A);
  static const Color borderStrong = Color(0xFF34343E);

  // Single disciplined accent (used sparingly for primary action & active state)
  static const Color accent = Color(0xFF2F81F7);
  static const Color accentBright = Color(0xFF58A6FF);
  static const Color accentMuted = Color(0x182F81F7);

  // Crisp neutral typography
  static const Color textPrimary = Color(0xFFF5F5F7);
  static const Color textSecondary = Color(0xFF9E9EA8);
  static const Color textMuted = Color(0xFF686873);

  // Semantic states (flat, restrained)
  static const Color success = Color(0xFF3FB950);
  static const Color successMuted = Color(0x183FB950);
  static const Color warning = Color(0xFFD29922);
  static const Color warningMuted = Color(0x18D29922);
  static const Color danger = Color(0xFFF85149);
  static const Color dangerMuted = Color(0x18F85149);
}

abstract final class DmSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

abstract final class DmRadius {
  static const double sm = 6;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 16;
  static const double pill = 999;
}

abstract final class DmDurations {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 180);
  static const Duration slow = Duration(milliseconds: 280);
}
