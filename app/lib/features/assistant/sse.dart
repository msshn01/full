import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/api_client.dart';

/// Server-Sent Events olayı (`event: delta` + `data: {...}`).
class SseEvent {
  const SseEvent(this.event, this.data);

  final String event;
  final String data;

  Map<String, dynamic> get json => jsonDecode(data) as Map<String, dynamic>;
}

/// Satır akışını SSE olaylarına çevirir. Boş satır olayı bitirir; `:` ile başlayan satırlar yorumdur.
Stream<SseEvent> parseSse(Stream<String> lines) async* {
  String? event;
  final data = <String>[];
  await for (final raw in lines) {
    final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
    if (line.isEmpty) {
      if (data.isNotEmpty) yield SseEvent(event ?? 'message', data.join('\n'));
      event = null;
      data.clear();
    } else if (line.startsWith(':')) {
      continue;
    } else if (line.startsWith('event:')) {
      event = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      final v = line.substring(5);
      data.add(v.startsWith(' ') ? v.substring(1) : v);
    }
  }
  if (data.isNotEmpty) yield SseEvent(event ?? 'message', data.join('\n'));
}

/// `POST path` isteğini açar ve gelen olayları akış olarak verir.
/// İlk cevap 20 sn içinde gelmezse veya iki olay arası 90 sn'yi geçerse hata verir.
Stream<SseEvent> postSse(ApiClient client, String path, Object body, {http.Client? httpClient}) async* {
  final c = httpClient ?? http.Client();
  try {
    final req = http.Request('POST', client.uri(path))
      ..headers.addAll(await client.headers())
      ..headers['Accept'] = 'text/event-stream'
      ..body = jsonEncode(body);
    final res = await c.send(req).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw ApiException(res.statusCode, 'Akışlı cevap açılamadı');
    }
    yield* parseSse(res.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(const Duration(seconds: 90)));
  } finally {
    if (httpClient == null) c.close();
  }
}
