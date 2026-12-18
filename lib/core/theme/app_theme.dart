import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette sobre : fond quasi noir, un seul accent.
abstract final class AppColors {
  static const background = Color(0xFF09090B);
  static const surface = Color(0xFF18181B);
  static const surfaceHigh = Color(0xFF27272A);
  static const border = Color(0xFF3F3F46);
  static const textPrimary = Color(0xFFFAFAFA);
  static const textMuted = Color(0xFFA1A1AA);
  static const accent = Color(0xFF4ADE80); // vert sobre
  static const warning = Color(0xFFFBBF24);
}

abstract final class AppTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.dark(
      surface: AppColors.surface,
      primary: AppColors.accent,
      onPrimary: AppColors.background,
      secondary: AppColors.accent,
      onSurface: AppColors.textPrimary,
      outline: AppColors.border,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
    );
    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border, width: 0.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.background,
        indicatorColor: AppColors.surfaceHigh,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
