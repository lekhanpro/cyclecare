import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Google Sans Flex rather than Google Sans. The static Google Sans family in
// google_fonts ships only w400–w700, and this app sets w800/w900 in ~150
// places; those would silently fall back to the nearest available weight and
// flatten every heading. Flex is the variable version of the same design and
// covers w100–w900.
class AppTextStyles {
  AppTextStyles._();

  static TextTheme get textTheme => GoogleFonts.googleSansFlexTextTheme().copyWith(
        displayLarge: GoogleFonts.googleSansFlex(
          fontSize: 57,
          height: 1.05,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.8,
        ),
        displayMedium: GoogleFonts.googleSansFlex(
          fontSize: 45,
          height: 1.08,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
        displaySmall: GoogleFonts.googleSansFlex(
          fontSize: 36,
          height: 1.1,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.35,
        ),
        headlineLarge: GoogleFonts.googleSansFlex(
          fontSize: 32,
          height: 1.15,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.25,
        ),
        headlineMedium: GoogleFonts.googleSansFlex(
          fontSize: 28,
          height: 1.18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.15,
        ),
        headlineSmall: GoogleFonts.googleSansFlex(
          fontSize: 24,
          height: 1.2,
          fontWeight: FontWeight.w800,
        ),
        titleLarge: GoogleFonts.googleSansFlex(
          fontSize: 22,
          height: 1.25,
          fontWeight: FontWeight.w800,
        ),
        titleMedium: GoogleFonts.googleSansFlex(
          fontSize: 16,
          height: 1.3,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        titleSmall: GoogleFonts.googleSansFlex(
          fontSize: 14,
          height: 1.3,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
        bodyLarge: GoogleFonts.googleSansFlex(
          fontSize: 16,
          height: 1.45,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        bodyMedium: GoogleFonts.googleSansFlex(
          fontSize: 14,
          height: 1.45,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        bodySmall: GoogleFonts.googleSansFlex(
          fontSize: 12.5,
          height: 1.4,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.15,
        ),
        labelLarge: GoogleFonts.googleSansFlex(
          fontSize: 14,
          height: 1.25,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.1,
        ),
        labelMedium: GoogleFonts.googleSansFlex(
          fontSize: 12,
          height: 1.25,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
        labelSmall: GoogleFonts.googleSansFlex(
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.25,
        ),
      );
}
