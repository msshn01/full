import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sehir_app/core/api_client.dart';
import 'package:sehir_app/features/assistant/assistant_controller.dart';
import 'package:sehir_app/features/assistant/sse.dart';

/// Normal uç çağrılırsa bunu döner (akış bozulunca yedek).
class _FakeClient implements ApiClient {
  int posts = 0;

  @override
  Future<dynamic> post(String path, [Object? body]) async {
    posts++;
    return {'reply': 'Normal uçtan cevap', 'sources': [], 'actions': [], 'mode': 'NORMAL', 'fallback': false};
  }

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => {
        'defaultProvider': 'gemini',
        'providers': [
          {'id': 'gemini', 'label': 'Gemini', 'model': 'gemini-3.5-flash-lite', 'local': false, 'available': true},
          {'id': 'ollama', 'label': 'Yerel model', 'model': 'qwen2.5:3b', 'local': true, 'available': true},
        ],
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SseEvent _delta(String t) => SseEvent('delta', jsonEncode({'text': t}));

void main() {
  test('SSE satırları olaylara çevrilir', () async {
    final events = await parseSse(Stream.fromIterable([
      ': yorum',
      'event:delta',
      'data:{"text":"Mer"}',
      '',
      'event:done',
      'data: {"reply":"Merhaba"}',
      '',
    ])).toList();

    expect(events.map((e) => e.event), ['delta', 'done']);
    expect(events[0].json['text'], 'Mer');
    expect(events[1].json['reply'], 'Merhaba');
  });

  test('Akışlı cevap harf harf yazılır, son mesaj kaynak ve butonlarla eklenir', () async {
    final client = _FakeClient();
    final seen = <String>[];
    final c = AssistantController(
      client: client,
      typingTick: const Duration(milliseconds: 1),
      streamer: (_) => Stream.fromIterable([
        _delta('Deprem anında '),
        _delta('çök, kapan, tutun.'),
        SseEvent('done', jsonEncode({
          'reply': 'Deprem anında çök, kapan, tutun.',
          'sources': [{'title': 'Deprem rehberi', 'url': null, 'updatedAt': '14.12.2026'}],
          'actions': [{'type': 'CALL', 'label': "112'yi ara", 'payload': {'number': '112'}}],
          'mode': 'NORMAL',
          'fallback': false,
        })),
      ]),
    );
    c.addListener(() {
      if (c.streamingText.isNotEmpty) seen.add(c.streamingText);
    });

    await c.send('Deprem olursa?');

    expect(client.posts, 0);
    expect(seen.length, greaterThan(2)); // tek seferde değil, parça parça yazıldı
    expect(c.messages.last.content, 'Deprem anında çök, kapan, tutun.');
    expect(c.messages.last.sources.single.title, 'Deprem rehberi');
    expect(c.messages.last.actions.single.type, 'CALL');
    expect(c.loading, isFalse);
    expect(c.streamingText, isEmpty);
  });

  test('Akış metin gelmeden bozulursa normal uca düşülür', () async {
    final client = _FakeClient();
    final c = AssistantController(
      client: client,
      streamer: (_) => Stream.error(ApiException(404, 'yok')),
    );

    await c.send('Merhaba');

    expect(client.posts, 1);
    expect(c.messages.last.content, 'Normal uçtan cevap');
  });

  test('Akış yarıda koparsa görülen metin korunur ve not düşülür', () async {
    final client = _FakeClient();
    final c = AssistantController(
      client: client,
      typingTick: const Duration(milliseconds: 1),
      streamer: (_) async* {
        yield _delta('Toplanma alanı Fatih Parkı');
        throw Exception('bağlantı koptu');
      },
    );

    await c.send('Toplanma alanı?');

    expect(client.posts, 0);
    expect(c.messages.last.content, startsWith('Toplanma alanı Fatih Parkı'));
    expect(c.messages.last.content, contains('Bağlantı kesildi'));
    expect(c.messages.last.fallback, isTrue);
  });

  test('Seçilen model isteğe eklenir ve hatırlanır', () async {
    SharedPreferences.setMockInitialValues({});
    Map<String, dynamic>? sent;
    final c = AssistantController(
      client: _FakeClient(),
      typingTick: const Duration(milliseconds: 1),
      streamer: (body) {
        sent = body;
        return Stream.fromIterable([
          SseEvent('done', jsonEncode({'reply': 'Tamam', 'mode': 'NORMAL', 'fallback': false, 'provider': 'ollama'})),
        ]);
      },
    );
    await c.loadModels();
    expect(c.provider, 'gemini');
    expect(c.models.map((m) => m.id), ['gemini', 'ollama']);

    await c.selectModel('ollama');
    await c.send('Merhaba');
    expect(sent!['provider'], 'ollama');
    expect(c.messages.last.provider, 'ollama');

    final again = AssistantController(client: _FakeClient());
    await again.loadModels();
    expect(again.provider, 'ollama');
  });
}
