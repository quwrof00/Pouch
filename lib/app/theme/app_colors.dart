import 'package:flutter/material.dart';

enum AppThemePreset {
  obsidianIndigo('Indigo'),
  nordicCobalt('Cobalt'),
  midnightTeal('Teal'),
  warmCharcoal('Emerald');

  final String label;
  const AppThemePreset(this.label);
}

class ThemePalette {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color primary;

  const ThemePalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.primary,
  });

  static ThemePalette forPreset(AppThemePreset preset) {
    switch (preset) {
      case AppThemePreset.obsidianIndigo:
        return const ThemePalette(
          background: Color(0xFF090A0F),
          surface: Color(0xFF141622),
          surfaceElevated: Color(0xFF1C1F30),
          border: Color(0xFF282C42),
          primary: Color(0xFF6366F1),
        );
      case AppThemePreset.nordicCobalt:
        return const ThemePalette(
          background: Color(0xFF0B0F14),
          surface: Color(0xFF131A22),
          surfaceElevated: Color(0xFF1A232E),
          border: Color(0xFF253241),
          primary: Color(0xFF3B82F6),
        );
      case AppThemePreset.midnightTeal:
        return const ThemePalette(
          background: Color(0xFF081012),
          surface: Color(0xFF101C1F),
          surfaceElevated: Color(0xFF17272B),
          border: Color(0xFF23383E),
          primary: Color(0xFF14B8A6),
        );
      case AppThemePreset.warmCharcoal:
        return const ThemePalette(
          background: Color(0xFF11100E),
          surface: Color(0xFF1B1916),
          surfaceElevated: Color(0xFF25221E),
          border: Color(0xFF2E2A25),
          primary: Color(0xFF22C55E),
        );
    }
  }
}

/// Semantic color tokens for the application's dark and light themes.
class AppColors {
  AppColors._();

  // Dark Theme Palette (Immersive Obsidian & Indigo)
  static const Color darkBackground = Color(0xFF090A0F);
  static const Color darkSurface = Color(0xFF141622);
  static const Color darkSurfaceElevated = Color(0xFF1C1F30);
  static const Color darkBorder = Color(0xFF282C42);
  static const Color darkHeroStart = Color(0xFF1E2240);
  static const Color darkHeroEnd = Color(0xFF141622);
  static const Color darkTextPrimary = Color(0xFFF3F5F8);
  static const Color darkTextSecondary = Color(0xFF9BA3B4);
  static const Color darkTextTertiary = Color(0xFF6B7280);

  // Light Theme Palette (Warm Paper Beige)
  static const Color lightBackground = Color(0xFFF4EFE6);
  static const Color lightSurface = Color(0xFFFAF7F2);
  static const Color lightSurfaceElevated = Color(0xFFEDE6DA);
  static const Color lightBorder = Color(0xFFDFD7C8);
  static const Color lightTextPrimary = Color(0xFF1C1917);
  static const Color lightTextSecondary = Color(0xFF57534E);
  static const Color lightTextTertiary = Color(0xFFA8A29E);

  // Restrained Accents (Obsidian & Indigo-Amber)
  static const Color primary = Color(0xFF6366F1);
  static const Color primaryMuted = Color(0xFF2E3061);

  // Semantic Financial Colors
  static const Color expense = Color(0xFFFF4D4F);
  static const Color income = Color(0xFF22C55E);
  static const Color warning = Color(0xFFFBBF24);
  static const Color info = Color(0xFF818CF8);

  // Category Palette (Monochrome Obsidian/Indigo tones — no rainbow clutter)
  static const List<Color> categoryPalette = [
    Color(0xFF6366F1), // Indigo
    Color(0xFF818CF8), // Soft Indigo
    Color(0xFF4F46E5), // Deep Indigo
    Color(0xFF9BA3B4), // Slate
    Color(0xFF6B7280), // Muted Slate
    Color(0xFF4B5563), // Charcoal Slate
    Color(0xFF22C55E), // Signal Green
    Color(0xFFF59E0B), // Signal Amber
    Color(0xFF374151), // Dark Slate
  ];
}

/// Global reusable semantic colors accessible via `context.appColors`.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color primary;
  final Color income;
  final Color expense;
  final Color warning;
  final Color info;
  final Color surfaceElevated;
  final Color border;

  const AppSemanticColors({
    required this.primary,
    required this.income,
    required this.expense,
    required this.warning,
    required this.info,
    required this.surfaceElevated,
    required this.border,
  });

  static const dark = AppSemanticColors(
    primary: AppColors.primary,
    income: AppColors.income,
    expense: AppColors.expense,
    warning: AppColors.warning,
    info: AppColors.info,
    surfaceElevated: AppColors.darkSurfaceElevated,
    border: AppColors.darkBorder,
  );

  static const light = AppSemanticColors(
    primary: AppColors.primary,
    income: AppColors.income,
    expense: AppColors.expense,
    warning: AppColors.warning,
    info: AppColors.info,
    surfaceElevated: AppColors.lightSurfaceElevated,
    border: AppColors.lightBorder,
  );

  @override
  AppSemanticColors copyWith({
    Color? primary,
    Color? income,
    Color? expense,
    Color? warning,
    Color? info,
    Color? surfaceElevated,
    Color? border,
  }) {
    return AppSemanticColors(
      primary: primary ?? this.primary,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      primary: Color.lerp(primary, other.primary, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

extension AppSemanticColorsX on BuildContext {
  AppSemanticColors get appColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.dark;
}
