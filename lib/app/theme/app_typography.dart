import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Distinctive typography: Bricolage Grotesque (UI & display) + Chivo Mono (amounts).
class AppTypography {
  AppTypography._();

  static final TextStyle displayLarge = GoogleFonts.bricolageGrotesque(
    fontSize: 33.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.15,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static final TextStyle displayMedium = GoogleFonts.bricolageGrotesque(
    fontSize: 27.6,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.18,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static final TextStyle headlineMedium = GoogleFonts.bricolageGrotesque(
    fontSize: 23.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.2,
  );

  static final TextStyle titleMedium = GoogleFonts.bricolageGrotesque(
    fontSize: 19.2,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    height: 1.25,
  );

  static final TextStyle bodyLarge = GoogleFonts.bricolageGrotesque(
    fontSize: 16.0,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static final TextStyle bodyMedium = GoogleFonts.bricolageGrotesque(
    fontSize: 13.3,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static final TextStyle labelLarge = GoogleFonts.bricolageGrotesque(
    fontSize: 13.3,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static final TextStyle labelSmall = GoogleFonts.bricolageGrotesque(
    fontSize: 11.1,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
  );

  static final TextStyle amount = GoogleFonts.chivoMono(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
