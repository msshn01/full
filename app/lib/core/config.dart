import 'package:flutter/foundation.dart';

/// Ortam ayarları `--dart-define` ile verilir; kod içine adres/anahtar yazılmaz.
///
/// Örnek:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080
///   flutter run -d chrome -t lib/main_panel.dart --dart-define=ADMIN_KEY=...
class AppConfig {
  AppConfig._();

  static const String _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Varsayılan: Android emülatöründen bilgisayara `10.0.2.2`, web'de `localhost`.
  static String get apiBaseUrl {
    if (_apiBaseUrl.isNotEmpty) return _apiBaseUrl;
    return kIsWeb ? 'http://localhost:8080' : 'http://10.0.2.2:8080';
  }

  /// Sadece panel kullanır (`X-Admin-Key`).
  static const String adminKey = String.fromEnvironment('ADMIN_KEY', defaultValue: 'dev-admin-key');

  /// Kriz modunun ne sıklıkla yoklanacağı.
  static const Duration cityModePollInterval = Duration(seconds: 5);
}
