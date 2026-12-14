import 'dart:convert';

import 'package:http/http.dart' as http;

/// JSON GET isteği. 8 saniyede cevap gelmezse hata fırlatır (çağıran örnek veriye düşer).
Future<Map<String, dynamic>> getJson(Uri uri, {Duration timeout = const Duration(seconds: 8)}) async {
  final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(timeout);
  if (res.statusCode != 200) {
    throw Exception('HTTP ${res.statusCode}: $uri');
  }
  return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
}

/// Dizi döndüren JSON servisleri için (ör. AFAD).
Future<List<dynamic>> getJsonList(Uri uri, {Duration timeout = const Duration(seconds: 8)}) async {
  final res = await http.get(uri, headers: {'Accept': 'application/json'}).timeout(timeout);
  if (res.statusCode != 200) {
    throw Exception('HTTP ${res.statusCode}: $uri');
  }
  return jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
}

/// Ham metin GET isteği (ör. RSS).
Future<String> getText(Uri uri, {Duration timeout = const Duration(seconds: 8)}) async {
  final res = await http.get(uri).timeout(timeout);
  if (res.statusCode != 200) {
    throw Exception('HTTP ${res.statusCode}: $uri');
  }
  return utf8.decode(res.bodyBytes);
}
