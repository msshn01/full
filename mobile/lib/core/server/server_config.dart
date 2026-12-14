import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sunucu (Spring, Temel) bağlantı ayarları: adres ve cihaz kimliği.
///
/// Adres öncelik sırası:
/// 1. Ayarlar → "Sunucu bağlantısı" ekranından girilen adres (telefonda saklanır).
/// 2. `--dart-define=API_BASE_URL=http://<laptop-IP>:8080` ile derlemede verilen adres.
/// 3. `http://127.0.0.1:8080`: telefon USB ile bağlıyken `adb reverse tcp:8080 tcp:8080` ile çalışır.
///
/// Kimlik: hesap sistemi yok. İlk açılışta rastgele bir UUID üretilir ve her istekte
/// `X-Device-Id` başlığıyla gönderilir (API sözleşmesi, CLAUDE.md).
class ServerConfig extends ChangeNotifier {
  ServerConfig({
    required this.deviceId,
    String? baseUrl,
    SharedPreferences? prefs,
  }) : _baseUrl = normalize(baseUrl ?? defaultBaseUrl) ?? fallbackBaseUrl,
       _prefs = prefs; // ignore: prefer_initializing_formals

  static const fallbackBaseUrl = 'http://127.0.0.1:8080';
  static const _definedBaseUrl = String.fromEnvironment('API_BASE_URL');
  static String get defaultBaseUrl =>
      _definedBaseUrl.isNotEmpty ? _definedBaseUrl : fallbackBaseUrl;

  static const _urlKey = 'server_base_url';
  static const _deviceKey = 'device_id';

  final String deviceId;
  final SharedPreferences? _prefs;
  String _baseUrl;

  String get baseUrl => _baseUrl;

  /// Telefonda saklanan ayarları okur; cihaz kimliği yoksa üretip saklar.
  static Future<ServerConfig> load() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      prefs = null; // ayar okunamazsa varsayılanlarla devam (demo çökmez)
    }
    var id = prefs?.getString(_deviceKey);
    if (id == null || id.isEmpty) {
      id = newDeviceId();
      await prefs?.setString(_deviceKey, id);
    }
    return ServerConfig(
      deviceId: id,
      baseUrl: prefs?.getString(_urlKey),
      prefs: prefs,
    );
  }

  /// Yeni adresi kaydeder. Geçersizse false döner ve hiçbir şey değişmez.
  /// Boş adres varsayılana döner.
  Future<bool> setBaseUrl(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      _baseUrl = normalize(defaultBaseUrl) ?? fallbackBaseUrl;
      await _prefs?.remove(_urlKey);
      notifyListeners();
      return true;
    }
    final url = normalize(trimmed);
    if (url == null) return false;
    _baseUrl = url;
    await _prefs?.setString(_urlKey, url);
    notifyListeners();
    return true;
  }

  /// Sunucu adresine göre tam adres: `/api/x` → `http://host:8080/api/x`.
  /// Zaten tam adres olanlar (http/https) olduğu gibi döner.
  Uri resolve(String pathOrUrl) {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return Uri.parse(pathOrUrl);
    }
    final path = pathOrUrl.startsWith('/') ? pathOrUrl : '/$pathOrUrl';
    return Uri.parse('$_baseUrl$path');
  }

  /// "192.168.1.5:8080" gibi girişleri "http://192.168.1.5:8080" yapar. Geçersizse null.
  static String? normalize(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;
    if (!s.contains('://')) s = 'http://$s';
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    final uri = Uri.tryParse(s);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return s;
  }

  /// Rastgele UUID (sürüm 4).
  static String newDeviceId([Random? random]) {
    final r = random ?? Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String hex(int from, int to) => b
        .sublist(from, to)
        .map((x) => x.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
