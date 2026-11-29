import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// All FireSafe colors in one place (same values as the Figma/canvas design).
class AppColors {
  AppColors._();

  // Brand
  static const red = Color(0xFFC62A1F);
  static const redDark = Color(0xFFB3261E);
  static const redTint = Color(0xFFFBE4E2);

  // Neutrals
  static const ink = Color(0xFF1A1D21); // main text, dark headers
  static const muted = Color(0xFF5B616B); // secondary text
  static const line = Color(0xFFE3E1DC); // borders
  static const ground = Color(0xFFF6F5F2); // page background

  // Status badge colors (background / text)
  static const pendingBg = Color(0xFFEEF0F2);
  static const pendingFg = Color(0xFF3D4450);
  static const scheduledBg = Color(0xFFE6EEFB);
  static const scheduledFg = Color(0xFF1E4DB7);
  static const progressBg = Color(0xFFFDF1DC);
  static const progressFg = Color(0xFF8A4B00);
  static const doneBg = Color(0xFFE3F3E8);
  static const doneFg = Color(0xFF1F6B3A);
  static const overdueBg = Color(0xFFFBE4E2);
  static const overdueFg = Color(0xFFA3221A);
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.red,
        primary: AppColors.red,
        onPrimary: Colors.white,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: AppColors.ground,
      // Inter for all normal text (set by font family name).
      fontFamily: GoogleFonts.inter().fontFamily,
    );

    // Archivo for the big headings.
    final textTheme = base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );

    return base.copyWith(
      textTheme: textTheme.copyWith(
        headlineMedium: GoogleFonts.archivo(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          color: AppColors.ink,
        ),
        titleLarge: GoogleFonts.archivo(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      // Bottom bar: white background, light-red pill behind the selected tab.
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.redTint,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.red,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: Color(0xFFCFCCC5)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
