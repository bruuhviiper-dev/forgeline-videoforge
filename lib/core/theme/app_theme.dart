import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark()  => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final textTheme = GoogleFonts.interTextTheme(
      isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    );
    final colorScheme = isDark
        ? const ColorScheme.dark(
            primary: AppColors.forgeVioletDarkMode,
            onPrimary: Colors.white,
            primaryContainer: AppColors.forgeVioletDark,
            onPrimaryContainer: Colors.white,
            secondary: AppColors.slateLight,
            surface: AppColors.surfaceDark,
            onSurface: Colors.white,
            surfaceContainerHighest: AppColors.cardDark,
            error: Color(0xFFFCA5A5),
          )
        : const ColorScheme.light(
            primary: AppColors.forgeViolet,
            onPrimary: Colors.white,
            primaryContainer: AppColors.forgeVioletLight,
            onPrimaryContainer: AppColors.ink,
            secondary: AppColors.slate,
            surface: AppColors.surfaceLight,
            onSurface: AppColors.ink,
            surfaceContainerHighest: AppColors.surfaceLight2,
            error: AppColors.error,
          );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}
