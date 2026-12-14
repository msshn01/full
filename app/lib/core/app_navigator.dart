import 'package:flutter/foundation.dart';

/// Uygulamadaki hedef ekranlar. Sunucudaki NAVIGATE aksiyonunun `screen` değerleriyle aynı
/// (bkz. CLAUDE.md → "Asistan aksiyonları").
enum AppScreen {
  daily('DAILY'),
  assistant('ASSISTANT'),
  reportForm('REPORT_FORM'),
  myReports('MY_REPORTS'),
  emergency('EMERGENCY'),
  assemblyPoints('ASSEMBLY_POINTS');

  const AppScreen(this.api);

  final String api;

  static AppScreen? fromApi(String? value) {
    for (final s in values) {
      if (s.api == value) return s;
    }
    return null;
  }
}

/// "Şu ekrana git" isteği.
/// - [section]: DAILY için bölüm (weather, outages, pharmacies, news ...)
/// - [itemId]: belirli bir kayıt (haber, ihbar, duyuru)
/// - [prefill]: REPORT_FORM için önceden doldurulacak alanlar (type, category, description)
class NavigationRequest {
  NavigationRequest({required this.screen, this.section, this.itemId, this.prefill = const {}});

  final AppScreen screen;
  final String? section;
  final String? itemId;
  final Map<String, dynamic> prefill;

  /// Asistanın NAVIGATE aksiyonunun payload'ından oluşturur.
  static NavigationRequest? fromPayload(Map<String, dynamic> payload) {
    final screen = AppScreen.fromApi(payload['screen'] as String?);
    if (screen == null) return null;
    return NavigationRequest(
      screen: screen,
      section: payload['section'] as String?,
      itemId: payload['itemId']?.toString(),
      prefill: (payload['prefill'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }
}

/// Ekranlar arası yönlendirme (asistan butonları, bildirimler vb.).
///
/// - Kabuk (AppShell) [pending] isteği dinler ve ilgili sekmeye geçer.
/// - Hedef ekran isteği [take] ile alır ve uygular. Örnek (ihbar formu):
///   ```dart
///   final req = context.read<AppNavigator>().take({AppScreen.reportForm});
///   if (req != null) { _description.text = req.prefill['description'] ?? ''; ... }
///   ```
class AppNavigator extends ChangeNotifier {
  NavigationRequest? _pending;

  NavigationRequest? get pending => _pending;

  void go(NavigationRequest request) {
    _pending = request;
    notifyListeners();
  }

  /// Bekleyen istek verilen ekranlardan birine aitse onu döndürür ve temizler.
  NavigationRequest? take(Set<AppScreen> screens) {
    final req = _pending;
    if (req == null || !screens.contains(req.screen)) return null;
    _pending = null;
    return req;
  }
}
