import 'package:flutter/material.dart';

import 'app_state.dart';

/// Uygulamanın renkleri. Durum renkleri beyaz zemin üzerinde okunaklı (WCAG AA)
/// olacak şekilde koyu tonlardan seçildi. Durum hiçbir zaman SADECE renkle
/// anlatılmaz: her zaman simge + yazı ile birlikte kullanılır.
class AppColors {
  AppColors._();

  static const brand = Color(0xFF0B5C8E); // Erzincan mavisi
  static const crisis = Color(0xFFB3261E); // kriz kırmızısı

  static const success = Color(0xFF1B7F3B);
  static const warning = Color(0xFF8A5A00);
  static const danger = Color(0xFFB3261E);
  static const info = Color(0xFF0B5C8E);

  static const successBg = Color(0xFFE3F4E8);
  static const warningBg = Color(0xFFFFF1D6);
  static const dangerBg = Color(0xFFFCE4E2);
  static const infoBg = Color(0xFFE1EEF7);
}

/// Boşluk ve köşe ölçüleri — her ekranda aynı ritim için.
class AppSpacing {
  AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const radius = 20.0;

  /// Dokunma hedefi en az bu kadar olmalı (yaşlı kullanıcılar için büyük tutuldu).
  static const minTouch = 56.0;
}

class AppTheme {
  AppTheme._();

  static ThemeData build(CityMode mode) {
    final isCrisis = mode == CityMode.crisis;
    final scheme = ColorScheme.fromSeed(
      seedColor: isCrisis ? AppColors.crisis : AppColors.brand,
      // fidelity: marka rengine sadık kalır; contrastLevel: daha okunaklı tonlar
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      contrastLevel: 0.5,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = _textTheme(base.textTheme, scheme);

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: isCrisis ? AppColors.crisis : scheme.surface,
        foregroundColor: isCrisis ? Colors.white : scheme.onSurface,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 2,
        titleTextStyle: text.titleLarge?.copyWith(
          color: isCrisis ? Colors.white : scheme.onSurface,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 80,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 14,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 28,
            color: states.contains(WidgetState.selected) ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
          textStyle: text.labelLarge,
        ),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: 12,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    );
  }

  /// Varsayılan Material yazılarından bir kademe büyük ve daha kalın.
  static TextTheme _textTheme(TextTheme t, ColorScheme scheme) {
    return t.copyWith(
      headlineMedium: t.headlineMedium?.copyWith(fontSize: 30, fontWeight: FontWeight.w800),
      headlineSmall: t.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
      titleLarge: t.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w700),
      titleMedium: t.titleMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleSmall: t.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      bodyLarge: t.bodyLarge?.copyWith(fontSize: 18, height: 1.4),
      bodyMedium: t.bodyMedium?.copyWith(fontSize: 16, height: 1.4),
      bodySmall: t.bodySmall?.copyWith(fontSize: 14, height: 1.35),
      labelLarge: t.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      labelMedium: t.labelMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  }
}
