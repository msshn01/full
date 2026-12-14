import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'server_config.dart';

/// Sunucuya ulaşılamadı ya da sunucu hata döndü.
/// Çağıran taraf bunu yakalar ve örnek veriye / yedek cevaba düşer (demo çökmez).
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException(${statusCode ?? '-'}): $message';
}

/// Spring sunucusuna JSON istekleri. Her isteğe `X-Device-Id` başlığını ekler.
///
/// Tek sorumluluğu HTTP: hangi veriyle ne yapılacağını bilmez
/// (o iş `data/` ve `features/` altındaki kaynak sınıflarındadır).
class ApiClient {
  ApiClient(
    this.config, {
    http.Client? client,
    this.timeout = const Duration(seconds: 6),
  }) : _client = client ?? http.Client();

  final ServerConfig config;
  final http.Client _client;
  final Duration timeout;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'X-Device-Id': config.deviceId,
  };

  Future<dynamic> get(String path, {Duration? timeout}) => _send(
    () => _client.get(config.resolve(path), headers: _headers),
    timeout,
  );

  Future<dynamic> post(String path, Object body, {Duration? timeout}) => _send(
    () => _client.post(
      config.resolve(path),
      headers: {..._headers, 'Content-Type': 'application/json; charset=utf-8'},
      body: jsonEncode(body),
    ),
    timeout,
  );

  /// `multipart/form-data` isteği (ör. ihbar: `data` JSON + isteğe bağlı `photo`).
  /// Her [jsonParts] parçası `application/json` olarak gider; Spring `@RequestPart`
  /// bunu nesneye çevirir.
  Future<dynamic> postMultipart(
    String path, {
    Map<String, Object> jsonParts = const {},
    List<http.MultipartFile> files = const [],
    Duration? timeout,
  }) => _send(() async {
    final req = http.MultipartRequest('POST', config.resolve(path))
      ..headers.addAll(_headers);
    jsonParts.forEach(
      (name, value) => req.files.add(
        http.MultipartFile.fromString(
          name,
          jsonEncode(value),
          contentType: MediaType('application', 'json', {'charset': 'utf-8'}),
        ),
      ),
    );
    req.files.addAll(files);
    return http.Response.fromStream(await _client.send(req));
  }, timeout);

  Future<dynamic> _send(
    Future<http.Response> Function() request,
    Duration? timeoutOverride,
  ) async {
    final http.Response res;
    try {
      res = await request().timeout(timeoutOverride ?? timeout);
    } on TimeoutException {
      throw ApiException('Sunucu zamanında cevap vermedi');
    } catch (e) {
      throw ApiException('Sunucuya ulaşılamadı: $e');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException('Sunucu hata döndü', statusCode: res.statusCode);
    }
    if (res.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('Sunucu cevabı okunamadı', statusCode: res.statusCode);
    }
  }
}
