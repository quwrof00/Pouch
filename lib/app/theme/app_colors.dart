import 'package:flutter/material.dart';

/// Semantic color tokens for the application's dark and light themes.
class AppColors {
  AppColors._();

  // Dark Theme Palette (Deep Charcoal, not pure black)
  static const Color darkBackground = Color(0xFF0F1115);
  static const Color darkSurface = Color(0xFF171A21);
  static const Color darkSurfaceElevated = Color(0xFF1F242D);
  static const Color darkBorder = Color(0xFF282E3A);
  static const Color darkTextPrimary = Color(0xFFF3F5F8);
  static const Color darkTextSecondary = Color(0xFF9BA3B4);
  static const Color darkTextTertiary = Color(0xFF6B7280);

  // Light Theme Palette
  static const Color lightBackground = Color(0xFFF6F7F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF0F2F5);
  static const Color lightBorder = Color(0xFFE4E7EC);
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF4B5563);
  static const Color lightTextTertiary = Color(0xFF9CA3AF);

  // Restrained Accents
  static const Color primary = Color(0xFF5B8DEF);
  static const Color primaryMuted = Color(0xFF263B66);

  // Semantic Financial Colors
  static const Color expense = Color(0xFFF87171);
  static const Color income = Color(0xFF34D399);
  static const Color warning = Color(0xFFFBBF24);
  static const Color info = Color(0xFF60A5FA);

  // Category Palette (Muted, distinguishable)
  static const List<Color> categoryPalette = [
    Color(0xFF5B8DEF), // Food / Blue
    Color(0xFF34D399), // Transport / Emerald
    Color(0xFFA78BFA), // Shopping / Violet
    Color(0xFFF472B6), // Entertainment / Pink
    Color(0xFFFBBF24), // Bills / Amber
    Color(0xFF38BDF8), // Education / Sky
    Color(0xFFF87171), // Health / Coral
    Color(0xFFFB923C), // Subscriptions / Orange
    Color(0xFF94A3B8), // Other / Slate
  ];
}
