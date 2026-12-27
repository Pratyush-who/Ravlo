import 'package:flutter/material.dart';

/// Design tokens for Daily Mind's dark navy, near-black, electric-blue UI.
abstract final class DmColors {
  // Surfaces (darkest to elevated)
  static const Color bg = Color(0xFF06090F);
  static const Color surface = Color(0xFF0C121D);
  static const Color surfaceElevated = Color(0xFF121A28);
  static const Color surfaceHover = Color(0xFF182235);
  static const Color canvas = Color(0xFF090E17);

  // Borders
  static const Color border = Color(0xFF1E2A3F);
  static const Color borderStrong = Color(0xFF2D3E5C);

  // Electric blue accent
  static const Color accent = Color(0xFF2B7FFF);
  static const Color accentBright = Color(0xFF5CA0FF);
  static const Color accentMuted = Color(0x222B7FFF);

  // Text (WCAG AA+ contrast on dark navy)
  static const Color textPrimary = Color(0xFFF1F5FB);
  static const Color textSecondary = Color(0xFF9BAAC2);
  static const Color textMuted = Color(0xFF6B7B95);

  // Semantic states
  static const Color success = Color(0xFF22C58B);
  static const Color successMuted = Color(0x1F22C58B);
  static const Color warning = Color(0xFFF5B041);
  static const Color warningMuted = Color(0x1FF5B041);
  static const Color danger = Color(0xFFEF5A6F);
  static const Color dangerMuted = Color(0x1FEF5A6F);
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
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;
}

abstract final class DmDurations {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 360);
}
