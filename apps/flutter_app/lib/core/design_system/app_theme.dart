import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:flutter/material.dart';

class DmTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: DmColors.accent,
      onPrimary: Colors.white,
      primaryContainer: DmColors.accentMuted,
      onPrimaryContainer: DmColors.accentBright,
      secondary: DmColors.accentBright,
      onSecondary: DmColors.bg,
      surface: DmColors.surface,
      onSurface: DmColors.textPrimary,
      surfaceContainerLowest: DmColors.bg,
      surfaceContainerLow: DmColors.surface,
      surfaceContainer: DmColors.surfaceElevated,
      surfaceContainerHigh: DmColors.surfaceHover,
      outline: DmColors.borderStrong,
      outlineVariant: DmColors.border,
      error: DmColors.danger,
      onError: Colors.white,
    );

    const textTheme = TextTheme(
      displaySmall: TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.0,
        height: 1.1,
        color: DmColors.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.2,
        color: DmColors.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        height: 1.25,
        color: DmColors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: DmColors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: DmColors.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.45,
        color: DmColors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: DmColors.textSecondary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        color: DmColors.textMuted,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: DmColors.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: DmColors.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: DmColors.textMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: DmColors.bg,
      textTheme: textTheme,
      dividerTheme: const DividerThemeData(
        color: DmColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: DmColors.bg,
        foregroundColor: DmColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: DmColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DmRadius.lg),
          side: const BorderSide(color: DmColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DmColors.surfaceElevated,
        hintStyle: const TextStyle(color: DmColors.textMuted),
        labelStyle: const TextStyle(color: DmColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DmSpacing.lg,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DmRadius.md),
          borderSide: const BorderSide(color: DmColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DmRadius.md),
          borderSide: const BorderSide(color: DmColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DmRadius.md),
          borderSide: const BorderSide(color: DmColors.accent, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: DmColors.surface,
        indicatorColor: DmColors.accentMuted,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? DmColors.accentBright : DmColors.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? DmColors.accentBright : DmColors.textMuted,
          );
        }),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: DmColors.surface,
        indicatorColor: DmColors.accentMuted,
        selectedIconTheme: IconThemeData(color: DmColors.accentBright),
        unselectedIconTheme: IconThemeData(color: DmColors.textMuted),
        selectedLabelTextStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: DmColors.accentBright,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: DmColors.textMuted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: DmColors.surfaceElevated,
        contentTextStyle: const TextStyle(color: DmColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DmRadius.md),
          side: const BorderSide(color: DmColors.borderStrong),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
