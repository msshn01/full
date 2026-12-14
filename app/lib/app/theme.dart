import 'package:flutter/material.dart';

/// Tasarım sistemi (sahibi: Emircan). Kriz modunda kırmızı tema.
class AppTheme {
  AppTheme._();

  static const Color primary = Color(0xFF1565C0);
  static const Color crisis = Color(0xFFC62828);

  static ThemeData normal() => _build(primary);

  static ThemeData crisisMode() => _build(crisis);

  static ThemeData _build(Color seed) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, primary: seed);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: AppBarTheme(backgroundColor: seed, foregroundColor: Colors.white),
      cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
    );
  }
}
