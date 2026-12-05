import 'package:flutter/material.dart';

abstract final class AppTheme {
  // BRIK Notched Deep-Teal & Warm-Bone Bento Design Tokens
  static const deepTeal = Color(0xFF062124);
  static const voidTeal = Color(0xFF031618);
  static const elevatedTeal = Color(0xFF0B2C30);
  static const borderTeal = Color(0xFF173D42);
  static const warmBone = Color(0xFFF4F2EC);
  static const warmBoneMuted = Color(0xFFE7E4DC);
  static const warmSurface = Color(0xFFFAF8F3);
  static const lavender = Color(0xFFC7C3F4);
  static const lavenderMuted = Color(0x33C7C3F4);

  // Backwards-compatible aliases mapped to the BRIK palette
  static const obsidian = deepTeal;
  static const canvasLight = warmBone;
  static const surfaceLight = warmSurface;
  static const surfaceMutedLight = warmBoneMuted;
  static const inkPrimary = deepTeal;
  static const inkSecondary = Color(0xFF566B6E);
  static const borderHairline = Color(0xFFDCD8CE);

  static const canvasDark = voidTeal;
  static const surfaceDark = elevatedTeal;
  static const borderDark = borderTeal;

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: deepTeal,
      brightness: Brightness.light,
      primary: deepTeal,
      onPrimary: warmBone,
      secondary: lavender,
      onSecondary: deepTeal,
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
        foregroundColor: inkPrimary,
        titleTextStyle: TextStyle(
          color: inkPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceLight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: borderHairline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: deepTeal,
          foregroundColor: warmBone,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: inkPrimary,
          side: const BorderSide(color: borderHairline),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: deepTeal,
        contentTextStyle: const TextStyle(color: warmBone, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static ThemeData dark() {
    const darkInkPrimary = warmBone;
    const darkInkSecondary = Color(0xFF93AEB2);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: deepTeal,
      brightness: Brightness.dark,
      primary: lavender,
      onPrimary: deepTeal,
      secondary: lavender,
      onSecondary: deepTeal,
      surface: surfaceDark,
      onSurface: darkInkPrimary,
      surfaceContainerHighest: const Color(0xFF10373C),
      outlineVariant: borderDark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvasDark,
      textTheme: _buildTextTheme(darkInkPrimary, darkInkSecondary),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: darkInkPrimary,
        titleTextStyle: TextStyle(
          color: darkInkPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: borderDark),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lavender,
          foregroundColor: deepTeal,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkInkPrimary,
          side: const BorderSide(color: borderDark),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: elevatedTeal,
        contentTextStyle: const TextStyle(color: warmBone, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderDark),
        ),
      ),
    );
  }

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    return TextTheme(
      headlineLarge: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.9,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w500,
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
        letterSpacing: -0.1,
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
      case 'qr':
        return const Color(0xFF0EA5E9);
      case 'payment':
        return const Color(0xFF059669);
      case 'bills':
        return const Color(0xFF0284C7);
      case 'medical':
        return const Color(0xFFE11D48);
      case 'reports':
        return const Color(0xFF4F46E5);
      case 'timetable':
        return const Color(0xFF14B8A6);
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
      case 'slides':
        return const Color(0xFF6366F1);
      case 'code_errors':
        return const Color(0xFFDC2626);
      case 'todo':
        return const Color(0xFF16A34A);
      case 'contacts':
        return const Color(0xFF0284C7);
      case 'memes':
        return const Color(0xFFF59E0B);
      case 'quotes':
        return const Color(0xFF9333EA);
      case 'hotels':
        return const Color(0xFF0D9488);
      case 'food_orders':
        return const Color(0xFFEA580C);
      case 'recipes':
        return const Color(0xFFD97706);
      case 'movies':
        return const Color(0xFFE11D48);
      case 'music':
        return const Color(0xFF10B981);
      case 'fashion':
        return const Color(0xFFDB2777);
      case 'fitness':
        return const Color(0xFF059669);
      case 'gaming':
        return const Color(0xFF7C3AED);
      case 'wifi_network':
        return const Color(0xFF0284C7);
      case 'app_settings':
        return const Color(0xFF475569);
      case 'wallpapers':
        return const Color(0xFF8B5CF6);
      case 'calendar_events':
        return const Color(0xFF2563EB);
      case 'news':
        return const Color(0xFFB91C1C);
      case 'blank_captures':
        return const Color(0xFF6B7280);
      default:
        return const Color(0xFF4B5563);
    }
  }
}
