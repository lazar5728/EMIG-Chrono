import 'package:flutter/material.dart';

class EmigTheme {
  static const blue = Color(0xFF124C97);
  static const red = Color(0xFFEC1C24);
  static const ink = Color(0xFF191C21);
  static const muted = Color(0xFF626A79);
  static const background = Color(0xFFF9F9FF);
  static const outline = Color(0xFFC3C6D3);
  static const green = Color(0xFF166534);
  static const greenContainer = Color(0xFFDCFCE7);
  static const amber = Color(0xFFB45309);
  static const amberContainer = Color(0xFFFEF3C7);
  static const redContainer = Color(0xFFFFDAD6);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: blue,
      primary: blue,
      secondary: red,
      surface: background,
      error: const Color(0xFFBA1A1A),
    ),
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(
      backgroundColor: blue,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: blue, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
  );
}
