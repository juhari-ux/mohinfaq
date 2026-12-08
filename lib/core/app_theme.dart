import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_spacing.dart';

/// Palet MohInfaq: biru tentera laut dengan aksen emas (gaya sahaja, tiada
/// aset jenama lain).
class AppColors {
  AppColors._();

  static const navy = Color(0xFF16277A);
  static const navyVariant = Color(0xFF2B3A7E);
  static const gold = Color(0xFFC9A063);
  static const lightBg = Color(0xFFFAFAFA);
  static const text = Color(0xFF18181B);
  static const textMuted = Color(0xFF737373);

  // Mod gelap
  static const darkBg = Color(0xFF0B1030);
  static const darkCard = Color(0xFF151D4F);
  static const darkPrimary = Color(0xFF6C7BE0);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.navy,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFDDE1F5),
      onPrimaryContainer: AppColors.navy,
      secondary: AppColors.gold,
      onSecondary: AppColors.text,
      secondaryContainer: const Color(0xFFF4EAD8),
      onSecondaryContainer: const Color(0xFF5A4220),
      tertiary: AppColors.navyVariant,
      surface: Colors.white,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textMuted,
      surfaceContainerHighest: const Color(0xFFF1F1F5),
      outlineVariant: const Color(0xFFE6E6EC),
      surfaceTint: Colors.transparent,
    );
    return _build(scheme, AppColors.lightBg, Colors.white);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.darkPrimary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.navyVariant,
      onPrimaryContainer: Colors.white,
      secondary: AppColors.gold,
      onSecondary: AppColors.text,
      secondaryContainer: const Color(0xFF4A3B22),
      onSecondaryContainer: const Color(0xFFF4EAD8),
      tertiary: const Color(0xFF8E9BE8),
      surface: AppColors.darkCard,
      onSurface: const Color(0xFFF2F2F7),
      onSurfaceVariant: const Color(0xFFB4B8D0),
      surfaceContainerHighest: const Color(0xFF1D2760),
      outlineVariant: const Color(0xFF2B3570),
      surfaceTint: Colors.transparent,
    );
    return _build(scheme, AppColors.darkBg, AppColors.darkCard);
  }

  static ThemeData _build(ColorScheme scheme, Color background, Color card) {
    final base = ThemeData(brightness: scheme.brightness, useMaterial3: true);
    final textTheme = GoogleFonts.poppinsTextTheme(base.textTheme).apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    const pill = StadiumBorder();
    final fieldRadius = BorderRadius.circular(AppRadius.lg);

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: c, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: background,
        foregroundColor: scheme.brightness == Brightness.light
            ? AppColors.navy
            : scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.brightness == Brightness.light
              ? AppColors.navy
              : scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: .10),
        margin: EdgeInsets.zero,
        color: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.brightness == Brightness.light
            ? Colors.white
            : scheme.surfaceContainerHighest,
        border: border(scheme.outlineVariant),
        enabledBorder: border(scheme.outlineVariant),
        focusedBorder: border(scheme.primary, 2),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 2),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.md,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: pill,
          textStyle:
              textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: pill,
          side: BorderSide(color: scheme.primary.withValues(alpha: .5)),
          foregroundColor: scheme.primary,
          textStyle:
              textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: pill,
          foregroundColor: scheme.primary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: pill,
        extendedTextStyle:
            textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      chipTheme: ChipThemeData(
        side: BorderSide(color: scheme.outlineVariant),
        shape: pill,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}
