import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'device_id.dart';

/// Sunucudan dönen hata ({ status, error, message, timestamp }).
class ApiException implements Exception {
  ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Tüm özellikler sunucuya bu sınıfla gider. Başlıkları ve JSON dönüşümünü halleder.
///
/// Kullanım:
///   final data = await ApiClient.instance.get('/api/daily/weather');
///   await ApiClient.instance.post('/api/safety-checks', {'status': 'SAFE'});
class ApiClient {
  ApiClient._({this.isAdmin = false});

  /// Vatandaş uygulaması için.
  static final ApiClient instance = ApiClient._();

  /// Panel için: her istekte `X-Admin-Key` gönderir.
  static final ApiClient admin = ApiClient._(isAdmin: true);

  final bool isAdmin;
  final http.Client _http = http.Client();
  static const _timeout = Duration(seconds: 20);

  Uri uri(String path, [Map<String, dynamic>? query]) {
    final q = query?.map((k, v) => MapEntry(k, v.toString()));
    return Uri.parse('${AppConfig.apiBaseUrl}$path').replace(queryParameters: q);
  }

  Future<Map<String, String>> headers({bool json = true}) async => {
        if (json) 'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-Device-Id': await DeviceId.get(),
        if (isAdmin) 'X-Admin-Key': AppConfig.adminKey,
      };

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final res = await _http.get(uri(path, query), headers: await headers()).timeout(_timeout);
    return _decode(res);
  }

  Future<dynamic> post(String path, [Object? body]) async {
    final res = await _http
        .post(uri(path), headers: await headers(), body: jsonEncode(body ?? {}))
        .timeout(_timeout);
    return _decode(res);
  }

  Future<dynamic> put(String path, [Object? body]) async {
    final res = await _http
        .put(uri(path), headers: await headers(), body: jsonEncode(body ?? {}))
        .timeout(_timeout);
    return _decode(res);
  }

  Future<dynamic> patch(String path, [Object? body]) async {
    final res = await _http
        .patch(uri(path), headers: await headers(), body: jsonEncode(body ?? {}))
        .timeout(_timeout);
    return _decode(res);
  }

  /// Fotoğraflı gönderim (ör. POST /api/reports).
  /// `data` alanı JSON metni olarak gider; Spring tarafı:
  /// `@RequestParam("data") String data, @RequestParam(value = "photo", required = false) MultipartFile photo`
  Future<dynamic> multipart(
    String path, {
    required Map<String, dynamic> data,
    List<int>? fileBytes,
    String fileField = 'photo',
    String fileName = 'photo.jpg',
  }) async {
    final req = http.MultipartRequest('POST', uri(path))
      ..headers.addAll(await headers(json: false))
      ..fields['data'] = jsonEncode(data);
    if (fileBytes != null) {
      req.files.add(http.MultipartFile.fromBytes(fileField, fileBytes, filename: fileName));
    }
    final res = await http.Response.fromStream(await req.send().timeout(_timeout));
    return _decode(res);
  }

  dynamic _decode(http.Response res) {
    final text = utf8.decode(res.bodyBytes);
    final body = text.isEmpty ? null : jsonDecode(text);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final message = body is Map && body['message'] != null ? body['message'].toString() : res.reasonPhrase ?? 'Hata';
    throw ApiException(res.statusCode, message);
  }
}
