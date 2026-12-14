import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sehir_asistan/core/app_navigator.dart';
import 'package:sehir_asistan/core/server/api_client.dart';
import 'package:sehir_asistan/core/server/city_mode_sync.dart';
import 'package:sehir_asistan/core/server/server_config.dart';
import 'package:sehir_asistan/data/announcements.dart';
import 'package:sehir_asistan/data/briefing.dart';
import 'package:sehir_asistan/features/assistant/assistant_controller.dart';
import 'package:sehir_asistan/features/assistant/assistant_models.dart';
import 'package:sehir_asistan/features/assistant/assistant_repository.dart';

/// Sahte sunucu: yol → JSON cevap. Diğer yollar 404.
ApiClient _api(Map<String, Object?> routes, {List<http.Request>? log}) {
  final config = ServerConfig(
    deviceId: 'test-cihaz',
    baseUrl: '192.168.43.10:8080',
  );
  return ApiClient(
    config,
    client: MockClient((req) async {
      log?.add(req);
      final body = routes[req.url.path];
      if (body == null) return http.Response('not found', 404);
      return http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

void main() {
  group('ServerConfig', () {
    test('adres düzeltilir: şema eklenir, sondaki / atılır', () {
      expect(
        ServerConfig.normalize('192.168.43.10:8080/'),
        'http://192.168.43.10:8080',
      );
      expect(ServerConfig.normalize('https://ornek.dev'), 'https://ornek.dev');
      expect(ServerConfig.normalize('   '), isNull);
      expect(ServerConfig.normalize('ftp://x'), isNull);
    });

    test('göreli adres sunucuya göre tamamlanır, tam adres değişmez', () {
      final c = ServerConfig(deviceId: 'x', baseUrl: 'http://10.0.0.2:8080');
      expect(
        c.resolve('/api/announcements').toString(),
        'http://10.0.0.2:8080/api/announcements',
      );
      expect(
        c.resolve('https://a.com/b.jpg').toString(),
        'https://a.com/b.jpg',
      );
    });

    test('cihaz kimliği UUID v4 biçiminde', () {
      final id = ServerConfig.newDeviceId();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(id),
        isTrue,
      );
    });
  });

  test('istekler X-Device-Id başlığıyla gider', () async {
    final log = <http.Request>[];
    final api = _api({
      '/api/city-mode': {'mode': 'NORMAL'},
    }, log: log);
    await api.get('/api/city-mode');
    expect(log.single.headers['X-Device-Id'], 'test-cihaz');
    expect(
      log.single.url.toString(),
      'http://192.168.43.10:8080/api/city-mode',
    );
  });

  test('sunucu duyuruları okunur: seviye, fotoğraf adresi, kimlik', () async {
    final api = _api({
      '/api/announcements': [
        {
          'id': 7,
          'title': 'Deprem tatbikatı',
          'body': 'Yarın 10:00',
          'level': 'EMERGENCY',
          'imageUrl': '/api/announcements/images/a.jpg',
          'createdAt': '2026-12-14T11:51:25Z',
        },
        {
          'id': 8,
          'title': 'Su kesintisi',
          'body': 'Fatih',
          'level': 'WARNING',
          'imageUrl': null,
          'createdAt': '2026-12-14T10:00:00Z',
        },
      ],
    });
    final data = await ServerAnnouncementSource(api).fetch();
    expect(data.isSample, isFalse);
    expect(data.items.first.id, 'srv-7');
    expect(data.items.first.level, AnnouncementLevel.acil);
    expect(
      data.items.first.imageUrl,
      'http://192.168.43.10:8080/api/announcements/images/a.jpg',
    );
    expect(data.items.last.level, AnnouncementLevel.uyari);
    expect(data.items.last.imageUrl, isNull);
  });

  test('sunucu kapalıysa duyurular örnek veriye düşer', () async {
    final source = FallbackAnnouncementSource(
      ServerAnnouncementSource(_api({})),
      const SeedAnnouncementSource(),
    );
    final data = await source.fetch();
    expect(data.isSample, isTrue);
    expect(data.items, isNotEmpty);
  });

  test('günün özeti okunur; sunucu yoksa null döner', () async {
    final api = _api({
      '/api/daily/briefing': {
        'greeting': 'İyi günler',
        'summary': 'Hava soğuk, yollar açık.',
        'highlights': [
          {'kind': 'WEATHER', 'text': '-3°C'},
        ],
        'source': 'LLM',
      },
    });
    final b = await ServerBriefingSource(api).fetch();
    expect(b!.summary, 'Hava soğuk, yollar açık.');
    expect(b.byAi, isTrue);
    expect(b.highlights.single.$1, 'WEATHER');
    expect(await ServerBriefingSource(_api({})).fetch(), isNull);
  });

  group('Asistan', () {
    test(
      'sunucu cevabı, kaynaklar ve butonlar okunur; geçmiş gönderilir',
      () async {
        final log = <http.Request>[];
        final api = _api({
          '/api/assistant/chat': {
            'reply': 'Bugün -3°C, buzlanma var.',
            'sources': [
              {'title': 'Open-Meteo', 'url': null},
            ],
            'actions': [
              {
                'type': 'NAVIGATE',
                'label': 'Hava durumu',
                'payload': {'screen': 'DAILY', 'section': 'weather'},
              },
            ],
            'mode': 'NORMAL',
            'fallback': false,
          },
        }, log: log);
        final controller = AssistantController(ServerAssistantRepository(api));
        await controller.send('Hava nasıl?');

        final reply = controller.messages.last;
        expect(reply.fromUser, isFalse);
        expect(reply.text, contains('buzlanma'));
        expect(reply.sources.single.title, 'Open-Meteo');
        expect(reply.actions.single.payload['section'], 'weather');
        final sent = jsonDecode(log.single.body) as Map<String, dynamic>;
        expect(sent['messages'], [
          {'role': 'user', 'content': 'Hava nasıl?'},
        ]);
      },
    );

    test('sunucuya ulaşılamazsa yedek cevap ve 112 butonu gelir', () async {
      final controller = AssistantController(
        ServerAssistantRepository(_api({})),
      );
      await controller.send('Merhaba');
      expect(controller.loading, isFalse);
      expect(controller.messages.last.fallback, isTrue);
      expect(controller.messages.last.actions.first.payload['number'], '112');
    });

    test('geçmiş en fazla 12 mesaj gönderilir', () async {
      final seen = <int>[];
      final controller = AssistantController(_CountingRepo(seen));
      for (var i = 0; i < 10; i++) {
        await controller.send('Soru $i');
      }
      expect(seen.last, AssistantController.maxHistory);
    });
  });

  group('Kriz modu takibi', () {
    test('yalnızca sunucudaki değer değişince haber verir', () async {
      var mode = {'mode': 'NORMAL', 'message': null};
      final changes = <(bool, String?)>[];
      final config = ServerConfig(deviceId: 'x', baseUrl: 'http://s:8080');
      final api = ApiClient(
        config,
        client: MockClient(
          (_) async => http.Response.bytes(utf8.encode(jsonEncode(mode)), 200),
        ),
      );
      final sync = CityModeSync(
        api: api,
        onChange: (c, m) => changes.add((c, m)),
      );

      await sync.poll();
      await sync.poll(); // aynı değer: tekrar haber vermez
      mode = {'mode': 'CRISIS', 'message': 'Deprem! Toplanma alanına gidin.'};
      await sync.poll();

      expect(changes, [
        (false, null),
        (true, 'Deprem! Toplanma alanına gidin.'),
      ]);
      expect(sync.reachable.value, isTrue);
    });

    test('sunucu kapalıysa sessizce bekler', () async {
      final changes = <bool>[];
      final sync = CityModeSync(
        api: _api({}),
        onChange: (c, _) => changes.add(c),
      );
      await sync.poll();
      expect(changes, isEmpty);
      expect(sync.reachable.value, isFalse);
    });
  });

  test('yönlendirme isteği bir kez alınır', () {
    final nav = AppNavigator()..open(AppTab.home, section: 'weather');
    expect(nav.takeSection(AppTab.assistant), isNull);
    expect(nav.takeTab(), AppTab.home);
    expect(nav.takeTab(), isNull);
    expect(nav.takeSection(AppTab.home), 'weather');
    expect(nav.takeSection(AppTab.home), isNull);
  });
}

class _CountingRepo implements AssistantRepository {
  _CountingRepo(this.seen);

  final List<int> seen;

  @override
  Future<ChatMessage> ask(List<ChatMessage> history) async {
    seen.add(history.length);
    return const ChatMessage(fromUser: false, text: 'Tamam');
  }
}
