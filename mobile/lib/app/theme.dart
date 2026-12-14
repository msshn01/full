import 'package:flutter/material.dart';

import 'app_state.dart';

/// Erzincan'a özel "Munzur & Bakır" renk paleti.
///
/// Munzur Dağları'nın derin alp mavisi, Girlevik Şelalesi'nin turkuazı ve
/// Erzincan bakır işçiliğinin sıcak bakır tonları bir araya getirildi.
/// Durum renkleri beyaz zemin üzerinde WCAG AA okunaklılığına uygundur ve
/// her zaman simge + metin ile birlikte kullanılır.
class AppColors {
  AppColors._();

  // Ana Erzincan kimlik renkleri
  static const brand = Color(0xFF0E4D7B); // Munzur mavisi
  static const brandDeep = Color(0xFF082B47); // Munzur gece laciverti
  static const alpineTeal = Color(0xFF157F8B); // Girlevik turkuazı
  static const copper = Color(0xFFC86A28); // Erzincan bakırı
  static const copperSoft = Color(0xFFFFF1E6);

  // Kriz modu renkleri
  static const crisis = Color(0xFFB71C1C); // Kriz kırmızısı
  static const crisisDeep = Color(0xFF7F0000);

  // Zemin ve kart yüzeyleri
  static const canvas = Color(0xFFF3F6FA); // Kar sisi zemin
  static const crisisCanvas = Color(0xFFFFF6F6);
  static const cardSurface = Color(0xFFFFFFFF);
  static const cardBorder = Color(0xFFE1E8F0);
  static const crisisCardBorder = Color(0xFFF5C6C6);

  // Semantik durum renkleri (WCAG AA)
  static const success = Color(0xFF16794B);
  static const warning = Color(0xFF9A5700);
  static const danger = Color(0xFFC62828);
  static const info = Color(0xFF0E5A8A);

  static const successBg = Color(0xFFE6F6EE);
  static const warningBg = Color(0xFFFFF3DD);
  static const dangerBg = Color(0xFFFDE8E8);
  static const infoBg = Color(0xFFE6F2FA);

  // Kart kategori vurguları
  static const weatherAccent = Color(0xFFC86A28); // Bakır gün batımı
  static const roadAccent = Color(0xFF53488C); // Geçit moru
  static const transitAccent = Color(0xFF0E5A8A); // Ulaşım mavisi
  static const prayerAccent = Color(0xFF0F766E); // Zümrüt yeşil
  static const eventAccent = Color(0xFF7E22CE); // Etkinlik eflatunu

  static const erzincanArtwork = 'photo/canmobil_logo.png';
}

/// Boşluk, köşe ve dokunma hedefi ölçüleri — her ekranda aynı görsel ritim.
class AppSpacing {
  AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const radius = 22.0;
  static const radiusSm = 14.0;

  /// Dokunma hedefi en az 56 px (her yaş grubu için rahat kullanım).
  static const minTouch = 56.0;
}

class AppTheme {
  AppTheme._();

  /// [highContrast]: görme engelliler için koyu yazı ve belirgin kenarlar.
  /// [largeTargets]: bedensel engelliler için daha büyük dokunma alanları.
  static ThemeData build(
    CityMode mode, {
    bool highContrast = false,
    bool largeTargets = false,
  }) {
    final isCrisis = mode == CityMode.crisis;
    final touch = largeTargets ? 72.0 : AppSpacing.minTouch;
    final seed = isCrisis ? AppColors.crisis : AppColors.brand;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: seed,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      contrastLevel: 0.35,
    );

    final scheme = baseScheme.copyWith(
      primary: isCrisis ? AppColors.crisis : AppColors.brand,
      secondary: isCrisis ? const Color(0xFFD32F2F) : AppColors.alpineTeal,
      tertiary: isCrisis ? const Color(0xFF9A3412) : AppColors.copper,
      surface: isCrisis ? AppColors.crisisCanvas : AppColors.canvas,
      surfaceContainerLow: AppColors.cardSurface,
      surfaceContainer: isCrisis
          ? const Color(0xFFFFEBEB)
          : const Color(0xFFEBF1F7),
      surfaceContainerHighest: isCrisis
          ? const Color(0xFFFCE0E0)
          : const Color(0xFFE6EEF6),
      outlineVariant: highContrast
          ? const Color(0xFF3D4B59)
          : isCrisis
          ? AppColors.crisisCardBorder
          : AppColors.cardBorder,
      onSurfaceVariant: highContrast ? const Color(0xFF111111) : null,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = _textTheme(base.textTheme, scheme, highContrast: highContrast);

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: highContrast ? Colors.white : scheme.surface,
      materialTapTargetSize: largeTargets
          ? MaterialTapTargetSize.padded
          : base.materialTapTargetSize,
      visualDensity: largeTargets
          ? const VisualDensity(horizontal: 2, vertical: 2)
          : base.visualDensity,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: isCrisis ? AppColors.crisis : AppColors.brandDeep,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 2,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: AppColors.cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          side: BorderSide(
            color: scheme.outlineVariant,
            width: highContrast ? 2 : 1,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(touch, touch),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: text.labelLarge,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(touch, touch),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: text.labelLarge,
          side: BorderSide(
            color: highContrast
                ? scheme.primary
                : scheme.primary.withValues(alpha: 0.35),
            width: highContrast ? 2.5 : 1.25,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(touch, touch),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: largeTargets ? 18 : 12,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  /// Varsayılan Material yazılarından daha okunaklı, net tipografi hiyerarşisi.
  static TextTheme _textTheme(
    TextTheme t,
    ColorScheme scheme, {
    bool highContrast = false,
  }) {
    return t
        .copyWith(
          displaySmall: t.displaySmall?.copyWith(
            fontSize: 38,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.0,
            height: 1.05,
          ),
          headlineMedium: t.headlineMedium?.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
          headlineSmall: t.headlineSmall?.copyWith(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
          titleLarge: t.titleLarge?.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
          titleMedium: t.titleMedium?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          titleSmall: t.titleSmall?.copyWith(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: t.bodyLarge?.copyWith(fontSize: 16.5, height: 1.42),
          bodyMedium: t.bodyMedium?.copyWith(fontSize: 15, height: 1.42),
          bodySmall: t.bodySmall?.copyWith(fontSize: 13.5, height: 1.35),
          labelLarge: t.labelLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          labelMedium: t.labelMedium?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        )
        .apply(
          bodyColor: highContrast ? Colors.black : const Color(0xFF102234),
          displayColor: highContrast ? Colors.black : const Color(0xFF0B1C2C),
        );
  }
}
