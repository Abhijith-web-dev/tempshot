import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const obsidian = Color(0xFF1C1F21);
  static const canvasLight = Color(0xFFF5F6F8);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceMutedLight = Color(0xFFECEEF2);
  static const inkPrimary = Color(0xFF14171A);
  static const inkSecondary = Color(0xFF6B7280);
  static const borderHairline = Color(0xFFE6E8EC);

  static const canvasDark = Color(0xFF0F1113);
  static const surfaceDark = Color(0xFF181B1E);
  static const borderDark = Color(0xFF282C31);

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: obsidian,
      brightness: Brightness.light,
      primary: obsidian,
      onPrimary: Colors.white,
      surface: surfaceLight,
      onSurface: inkPrimary,
      surfaceContainerHighest: surfaceMutedLight,
      outlineVariant: borderHairline,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvasLight,
      textTheme: _buildTextTheme(inkPrimary, inkSecondary),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: inkPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceLight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: borderHairline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: obsidian,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkPrimary,
          side: const BorderSide(color: borderHairline),
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }

  static ThemeData dark() {
    const darkPrimary = Color(0xFFF3F4F6);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: obsidian,
      brightness: Brightness.dark,
      primary: darkPrimary,
      onPrimary: obsidian,
      surface: surfaceDark,
      onSurface: const Color(0xFFF3F4F6),
      outlineVariant: borderDark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvasDark,
      textTheme: _buildTextTheme(
        const Color(0xFFF3F4F6),
        const Color(0xFF9CA3AF),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Color(0xFFF3F4F6),
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: borderDark),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkPrimary,
          foregroundColor: obsidian,
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    return TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: primary,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: secondary,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: secondary,
      ),
    );
  }

  static Color categoryColor(String category) {
    switch (category) {
      case 'ephemeral':
        return const Color(0xFFD97706);
      case 'payment':
        return const Color(0xFF059669);
      case 'bills':
        return const Color(0xFF0284C7);
      case 'medical':
        return const Color(0xFFE11D48);
      case 'reports':
        return const Color(0xFF4F46E5);
      case 'ticket':
        return const Color(0xFF2563EB);
      case 'forms':
        return const Color(0xFF6D28D9);
      case 'notes':
        return const Color(0xFF0891B2);
      case 'social':
        return const Color(0xFFDB2777);
      case 'greetings':
        return const Color(0xFFEC4899);
      case 'posters':
        return const Color(0xFF8B5CF6);
      case 'wishlist':
        return const Color(0xFFEA580C);
      case 'career':
        return const Color(0xFFB45309);
      case 'coupons':
        return const Color(0xFFC026D3);
      case 'maps':
        return const Color(0xFF0D9488);
      case 'protected':
        return const Color(0xFF7C3AED);
      default:
        return const Color(0xFF4B5563);
    }
  }
}
