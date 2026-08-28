import 'package:flutter/material.dart';

class AppTheme {
  // Primary palette
  static const Color primaryBlue     = Color(0xFF1565C0);
  static const Color accentBlue      = Color(0xFF1E88E5);
  static const Color lightBlue       = Color(0xFF42A5F5);
  static const Color darkNavy        = Color(0xFF0D1B2A);
  static const Color background      = Color(0xFFF0F4FF);
  static const Color cardWhite       = Color(0xFFFFFFFF);
  static const Color textDark        = Color(0xFF0D1B2A);
  static const Color textGrey        = Color(0xFF6B7280);
  static const Color inputBorder     = Color(0xFFDDE3F0);

  static ThemeData get lightTheme => ThemeData(
        primaryColor: primaryBlue,
        scaffoldBackgroundColor: background,
        fontFamily: 'Roboto',
        colorScheme: const ColorScheme.light(
          primary: primaryBlue,
          secondary: accentBlue,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7F9FF),
          hintStyle: const TextStyle(color: Color(0xFFADB5C7), fontSize: 14),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: inputBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: inputBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: accentBlue, width: 2),
          ),
        ),
      );
}
