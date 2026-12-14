import 'package:flutter/material.dart';

/// Panelin renk, cam (Liquid Glass) ve ölçü değerleri.
/// Apple / iOS 26 Liquid Glass estetiği: yumuşak soğuk tuval, yarı saydam buzlu cam yüzeyler,
/// ince parlak kenarlar, canlı Apple sistem renkleri ve net tipografik hiyerarşi.
class Pt {
  Pt._();

  // Zemin ve yüzeyler
  static const bg = Color(0xFFEEF2F7);
  static const bgGlowTop = Color(0xFFDCE8FF);
  static const bgGlowBottom = Color(0xFFE7ECF8);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceGlass = Color(0xD9FFFFFF); // ~%85 opak buzlu cam
  static const surfaceMuted = Color(0xFFF3F6FA);
  static const border = Color(0x180F172A); // ince, yumuşak cam çerçevesi
  static const borderStrong = Color(0x280F172A);
  static const glassHighlight = Color(0xE6FFFFFF); // üst parlaklık çizgisi

  // Metin (Apple label hiyerarşisi)
  static const ink = Color(0xFF111827);
  static const ink2 = Color(0xFF4B5563);
  static const ink3 = Color(0xFF868E9B);

  // Kenar çubuğu (açık buzlu cam kenar çubuğu için uyumlu tokenlar)
  static const side = Color(0xCCFFFFFF);
  static const sideHover = Color(0x100F172A);
  static const sideText = Color(0xFF525A68);

  // Vurgu ve durum renkleri (Apple iOS sistem paleti)
  static const accent = Color(0xFF007AFF);
  static const accentDeep = Color(0xFF005EC4);
  static const accentSoft = Color(0x1A007AFF);
  static const indigo = Color(0xFF5856D6);
  static const teal = Color(0xFF0EA5B7);

  static const success = Color(0xFF1E9E4A);
  static const successBright = Color(0xFF34C759);
  static const successSoft = Color(0x1A34C759);

  static const warning = Color(0xFFD97706);
  static const warningBright = Color(0xFFFF9500);
  static const warningSoft = Color(0x1EFF9500);

  static const danger = Color(0xFFD92D20);
  static const dangerBright = Color(0xFFFF3B30);
  static const dangerSoft = Color(0x1AFF3B30);

  static const radius = 18.0;
  static const radiusSm = 12.0;
  static const radiusPill = 999.0;
  static const gap = 16.0;

  /// Yüzen kartlar için yumuşak çok katmanlı Apple gölgesi.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x0A0F172A), blurRadius: 24, offset: Offset(0, 8), spreadRadius: -4),
    BoxShadow(color: Color(0x060F172A), blurRadius: 6, offset: Offset(0, 2)),
  ];

  /// Harita üstündeki cam kontroller için belirgin derinlik gölgesi.
  static const List<BoxShadow> glassShadow = [
    BoxShadow(color: Color(0x1A0F172A), blurRadius: 20, offset: Offset(0, 8), spreadRadius: -4),
    BoxShadow(color: Color(0x0D0F172A), blurRadius: 4, offset: Offset(0, 1)),
  ];

  /// Aciliyet 1-5 rengi.
  static Color urgency(int u) => switch (u) {
        <= 1 => const Color(0xFF8E95A2),
        2 => const Color(0xFF007AFF),
        3 => const Color(0xFFE5A000),
        4 => const Color(0xFFFF7A00),
        _ => dangerBright,
      };

  static const tabular = [FontFeature.tabularFigures()];
}

class PanelTheme {
  PanelTheme._();

  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: Pt.accent,
      primary: Pt.accent,
      secondary: Pt.indigo,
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
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.7, fontSize: 26),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4, fontSize: 19),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2, fontSize: 15),
        titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.1, fontSize: 13.5),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 13.5, height: 1.45),
        bodySmall: text.bodySmall?.copyWith(fontSize: 12, color: Pt.ink2),
        labelSmall: text.labelSmall?.copyWith(fontSize: 11, letterSpacing: 0.4, color: Pt.ink3),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: Pt.surfaceMuted,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        hintStyle: const TextStyle(color: Pt.ink3, fontSize: 13.5),
        labelStyle: const TextStyle(color: Pt.ink2, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Pt.radiusSm),
          borderSide: const BorderSide(color: Pt.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Pt.radiusSm),
          borderSide: const BorderSide(color: Pt.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Pt.radiusSm),
          borderSide: const BorderSide(color: Pt.accent, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Pt.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, letterSpacing: -0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Pt.ink,
          backgroundColor: Pt.surfaceGlass,
          side: const BorderSide(color: Pt.borderStrong),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, letterSpacing: -0.1),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Pt.accent,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return Pt.accent;
            return Pt.surfaceGlass;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return Colors.white;
            return Pt.ink2;
          }),
          side: const WidgetStatePropertyAll(BorderSide(color: Pt.borderStrong)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Pt.surfaceGlass,
        selectedColor: Pt.accentSoft,
        side: const BorderSide(color: Pt.border),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: Pt.ink),
        checkmarkColor: Pt.accent,
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: Pt.accent,
        inactiveTrackColor: const Color(0x1F0F172A),
        thumbColor: Colors.white,
        overlayColor: Pt.accentSoft,
        trackHeight: 4,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xF5FFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Pt.glassHighlight),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: const Color(0xF5FFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Pt.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xE6111827),
        width: 420,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: const Color(0xEB111827),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
        waitDuration: const Duration(milliseconds: 260),
      ),
    );
  }
}
