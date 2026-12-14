import 'package:flutter/material.dart';

/// Panelin renk ve ölçü değerleri. Sade, yoğun bilgi gösteren bir yönetim ekranı için:
/// nötr zemin, beyaz yüzeyler, ince çizgiler, tek vurgu rengi. Kırmızı yalnızca kriz ve yüksek aciliyet için.
class Pt {
  Pt._();

  // Zemin ve yüzeyler
  static const bg = Color(0xFFF5F5F2);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFFAFAF8);
  static const border = Color(0xFFE4E3DE);
  static const borderStrong = Color(0xFFD2D0C9);

  // Metin
  static const ink = Color(0xFF191A1C);
  static const ink2 = Color(0xFF55565A);
  static const ink3 = Color(0xFF8C8B87);

  // Kenar çubuğu
  static const side = Color(0xFF15171B);
  static const sideHover = Color(0xFF22252B);
  static const sideText = Color(0xFFB9BBC0);

  // Vurgu ve durum renkleri
  static const accent = Color(0xFF1D4F84);
  static const accentSoft = Color(0xFFE8EEF6);
  static const success = Color(0xFF2D7A55);
  static const successSoft = Color(0xFFE6F2EB);
  static const warning = Color(0xFFB7791F);
  static const warningSoft = Color(0xFFFBF1DE);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFBEAE8);

  static const radius = 10.0;
  static const gap = 16.0;

  /// Aciliyet 1-5 rengi.
  static Color urgency(int u) => switch (u) {
        <= 1 => const Color(0xFF9A9993),
        2 => const Color(0xFF4F7FA8),
        3 => const Color(0xFFC0951E),
        4 => const Color(0xFFDA6B2A),
        _ => danger,
      };

  static const tabular = [FontFeature.tabularFigures()];
}

class PanelTheme {
  PanelTheme._();

  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: Pt.accent,
      primary: Pt.accent,
      surface: Pt.surface,
      error: Pt.danger,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: Pt.ink, displayColor: Pt.ink);
    return base.copyWith(
      scaffoldBackgroundColor: Pt.bg,
      dividerColor: Pt.border,
      dividerTheme: const DividerThemeData(color: Pt.border, thickness: 1, space: 1),
      textTheme: text.copyWith(
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.4, fontSize: 22),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.3, fontSize: 18),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 14.5),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 13.5, height: 1.45),
        bodySmall: text.bodySmall?.copyWith(fontSize: 12, color: Pt.ink2),
        labelSmall: text.labelSmall?.copyWith(fontSize: 11, letterSpacing: 0.4, color: Pt.ink3),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: Pt.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        hintStyle: const TextStyle(color: Pt.ink3, fontSize: 13.5),
        labelStyle: const TextStyle(color: Pt.ink2, fontSize: 13.5),
        border:
            OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Pt.border)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Pt.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Pt.accent, width: 1.4)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Pt.accent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Pt.ink,
          side: const BorderSide(color: Pt.borderStrong),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Pt.accent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: Pt.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Pt.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Pt.border)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Pt.ink,
        width: 420,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: Pt.ink, borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
        waitDuration: const Duration(milliseconds: 300),
      ),
    );
  }
}
