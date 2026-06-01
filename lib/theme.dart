import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TapLoopColors {
  static const white = Color(0xFFFFFFFF);
  static const soft = Color(0xFFF6F8FB);
  static const text = Color(0xFF101828);
  static const muted = Color(0xFF667085);
  static const muted2 = Color(0xFF98A2B3);
  static const line = Color(0xFFE4E7EC);
  static const brand = Color(0xFFFF5A3D);
  static const orange = Color(0xFFFD9147);
  static const ink = Color(0xFF111827);
  static const success = Color(0xFF16A34A);
  static const danger = Color(0xFFDC2626);
  static const warning = Color(0xFFF59E0B);
}

ThemeData tapLoopTheme() {
  final base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: TapLoopColors.white,
    colorScheme: ColorScheme.fromSeed(
      seedColor: TapLoopColors.brand,
      primary: TapLoopColors.ink,
      secondary: TapLoopColors.brand,
      surface: TapLoopColors.white,
    ),
    textTheme: GoogleFonts.dmSansTextTheme(base.textTheme).copyWith(
      displayLarge: GoogleFonts.outfit(
        fontSize: 52,
        height: 1.02,
        fontWeight: FontWeight.w700,
        color: TapLoopColors.text,
        letterSpacing: -1.5,
      ),
      headlineLarge: GoogleFonts.outfit(
        fontSize: 40,
        height: 1.08,
        fontWeight: FontWeight.w700,
        color: TapLoopColors.text,
        letterSpacing: -1,
      ),
      headlineMedium: GoogleFonts.outfit(
        fontSize: 28,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: TapLoopColors.text,
      ),
      titleLarge: GoogleFonts.outfit(
        fontSize: 22,
        height: 1.18,
        fontWeight: FontWeight.w700,
        color: TapLoopColors.text,
      ),
      titleMedium: GoogleFonts.outfit(
        fontSize: 18,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: TapLoopColors.text,
      ),
      bodyLarge: GoogleFonts.dmSans(
        fontSize: 17,
        height: 1.55,
        fontWeight: FontWeight.w500,
        color: TapLoopColors.muted,
      ),
      bodyMedium: GoogleFonts.dmSans(
        fontSize: 15,
        height: 1.45,
        fontWeight: FontWeight.w500,
        color: TapLoopColors.muted,
      ),
      labelLarge: GoogleFonts.dmSans(
        fontSize: 15,
        height: 1,
        fontWeight: FontWeight.w800,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TapLoopColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      labelStyle: const TextStyle(color: TapLoopColors.muted, fontWeight: FontWeight.w700),
      hintStyle: const TextStyle(color: TapLoopColors.muted2),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: TapLoopColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: TapLoopColors.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: TapLoopColors.ink, width: 1.4)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: TapLoopColors.danger)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: TapLoopColors.ink,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: GoogleFonts.dmSans(fontSize: 15, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: TapLoopColors.ink,
        side: const BorderSide(color: TapLoopColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: GoogleFonts.dmSans(fontSize: 15, fontWeight: FontWeight.w800),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: GoogleFonts.dmSans(fontWeight: FontWeight.w700, color: Colors.white),
    ),
  );
}
