import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF0E6B6B);
  static const Color primaryLight = Color(0xFF14847E);
  static const Color accent = Color(0xFFE07A5F);
  static const Color background = Color(0xFFF5F7F9);
  static const Color cardBorder = Color(0xFFE2E8EC);
  static const Color ink = Color(0xFF162126);
  static const Color mutedInk = Color(0xFF5A6B73);

  static ThemeData build() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      secondary: accent,
      surface: Colors.white,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: cardBorder),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: primary.withValues(alpha: 0.14),
        side: const BorderSide(color: cardBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        labelStyle: const TextStyle(
          color: ink,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: cardBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
      ),
    );
  }

  static (IconData, Color) categoryStyle(String categoria) {
    final normalized = categoria.toLowerCase();
    if (normalized.contains('museu')) {
      return (Icons.museum_outlined, const Color(0xFF5B5CE2));
    }
    if (normalized.contains('parque')) {
      return (Icons.park_outlined, const Color(0xFF2E8B57));
    }
    if (normalized.contains('cafe')) {
      return (Icons.coffee_outlined, const Color(0xFF9C5B2E));
    }
    if (normalized.contains('restaurante') || normalized.contains('gastro')) {
      return (Icons.restaurant_outlined, const Color(0xFFD9653B));
    }
    if (normalized.contains('teatro') || normalized.contains('cinema')) {
      return (Icons.theater_comedy_outlined, const Color(0xFFB5446E));
    }
    if (normalized.contains('biblioteca')) {
      return (Icons.menu_book_outlined, const Color(0xFF3E6B9E));
    }
    if (normalized.contains('evento')) {
      return (Icons.celebration_outlined, const Color(0xFFC83E72));
    }
    return (Icons.account_balance_outlined, primary);
  }
}

