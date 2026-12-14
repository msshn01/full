import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sehir_asistan/app/app.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:sehir_asistan/core/app_navigator.dart';
import 'package:sehir_asistan/core/location/location_service.dart';
import 'package:sehir_asistan/core/server/api_client.dart';
import 'package:sehir_asistan/core/server/server_config.dart';
import 'package:sehir_asistan/core/services.dart';
import 'package:sehir_asistan/features/assistant/assistant_models.dart';
import 'package:sehir_asistan/features/assistant/assistant_page.dart';
import 'package:sehir_asistan/features/assistant/assistant_repository.dart';
import 'package:sehir_asistan/features/report/report_models.dart';
import 'package:sehir_asistan/features/report/report_page.dart';
import 'package:sehir_asistan/features/report/report_repository.dart';

/// Sabit bir konum veren sahte konum servisi (Erzincan merkez).
class _FakeLocation implements LocationProvider {
  _FakeLocation([this.point]);

  final GeoPoint? point;

  @override
  final ValueNotifier<LocationStatus> status = ValueNotifier(
    LocationStatus.granted,
  );

  @override
  Future<GeoPoint?> current({Duration timeout = Duration.zero}) async => point;

  @override
  Future<LocationStatus> requestPermission() async => status.value;

  @override
  Future<void> openSettings() async {}
}

/// Gönderilen ihbarları kaydeden sahte gönderici.
class _FakeReports implements ReportRepository {
  _FakeReports({this.fail});

  final ApiException? fail;
  final sent = <(ReportDraft, GeoPoint?)>[];

  @override
  Future<ReportReceipt> submit(ReportDraft draft, {GeoPoint? at}) async {
    if (fail != null) throw fail!;
    sent.add((draft, at));
    return const ReportReceipt(id: '42', urgency: 3);
  }
}

/// Tek cevap veren sahte asistan.
class _FakeAssistant implements AssistantRepository {
  _FakeAssistant(this.reply);

  final ChatMessage reply;

  @override
  Future<ChatMessage> ask(List<ChatMessage> history) async => reply;
}

const _erzincan = GeoPoint(39.7467, 39.4914, accuracyM: 12);

ApiClient _api(MockClientHandler handler) => ApiClient(
  ServerConfig(deviceId: 'test-cihaz', baseUrl: '127.0.0.1:8080'),
  client: MockClient(handler),
);

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Formun tamamı tek ekrana sığsın diye uzun bir telefon ekranı (360×1600).
void _tallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget _host(AppServices services, Widget child) => ServicesScope(
  services: services,
  child: AppScope(
    state: AppState(),
    child: MaterialApp(home: Scaffold(body: child)),
  ),
);

void main() {
  group('Asistan konumu', () {
    test('konum varsa lat/lng sunucuya gider', () async {
      Map<String, dynamic>? body;
      final api = _api((req) async {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json({'reply': 'En yakın alan Fatih Parkı.'});
      });
      final repo = ServerAssistantRepository(
        api,
        location: _FakeLocation(_erzincan),
      );
      await repo.ask([
        const ChatMessage(fromUser: true, text: 'En yakın toplanma alanı?'),
      ]);
      expect(body!['lat'], 39.7467);
      expect(body!['lng'], 39.4914);
    });

    test('konum yoksa soru yine gider, lat/lng eklenmez', () async {
      Map<String, dynamic>? body;
      final api = _api((req) async {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return _json({'reply': 'Konum izni verirseniz sıralayabilirim.'});
      });
      final repo = ServerAssistantRepository(api, location: _FakeLocation());
      final reply = await repo.ask([
        const ChatMessage(fromUser: true, text: 'Toplanma alanı?'),
      ]);
      expect(reply.text, contains('Konum'));
      expect(body!.containsKey('lat'), isFalse);
      expect(body!.containsKey('lng'), isFalse);
    });
  });

  test('asistan cevabında **kalın** kalın, "- " madde işareti olur', () {
    final spans = replySpans('Yakın alanlar:\n- **Fatih Parkı**: 0,4 km');
    final plain = spans.map((s) => s.text).join();
    expect(plain, 'Yakın alanlar:\n• Fatih Parkı: 0,4 km');
    final bold = spans.firstWhere((s) => s.text == 'Fatih Parkı');
    expect(bold.style?.fontWeight, FontWeight.w700);
    expect(plain, isNot(contains('**')));
  });

  group('İhbar ön bilgisi', () {
    test('navigator prefill yalnızca kendi sekmesine ve bir kez verilir', () {
      final nav = AppNavigator()
        ..open(AppTab.report, prefill: {'type': 'ARIZA'});
      expect(nav.takePrefill(AppTab.home), isNull);
      expect(nav.takePrefill(AppTab.report), {'type': 'ARIZA'});
      expect(nav.takePrefill(AppTab.report), isNull);
    });

    test('prefill kodları çözülür, bilinmeyen kod varsayılana düşer', () {
      final d = ReportDraft.fromPrefill({
        'type': 'ariza',
        'category': 'AYDINLATMA',
        'description': '  Sokak lambası yanmıyor  ',
      });
      expect(d.type, ReportType.ariza);
      expect(d.category?.label, 'Aydınlatma');
      expect(d.description, 'Sokak lambası yanmıyor');

      final bad = ReportDraft.fromPrefill({'type': 'XYZ', 'category': '?'});
      expect(bad.type, ReportType.ihbar);
      expect(bad.category, isNull);
      expect(bad.isValid, isFalse);
    });

    test('seçili kriz kategorisi normal listede de görünür', () {
      final enkaz = ReportCategory.fromCode('ENKAZ')!;
      final list = ReportCategory.visible(
        crisisMode: false,
        type: ReportType.ihbar,
        selected: enkaz,
      );
      expect(list.first, enkaz);
      expect(list, containsAll(ReportCategory.normal));
    });

    test('sunucuya multipart: data parçası JSON, konumla birlikte', () async {
      late http.Request sent;
      final api = _api((req) async {
        sent = req;
        return _json({'id': 7, 'urgency': 4, 'department': 'Fen İşleri'});
      });
      final receipt = await ServerReportRepository(api).submit(
        ReportDraft(
          type: ReportType.ariza,
          category: ReportCategory.fromCode('ALTYAPI_YOL'),
          description: 'Yolda büyük çukur var',
        ),
        at: _erzincan,
      );
      expect(sent.url.path, '/api/reports');
      expect(sent.headers['content-type'], startsWith('multipart/form-data'));
      expect(sent.headers['X-Device-Id'], 'test-cihaz');
      final raw = utf8.decode(sent.bodyBytes);
      expect(raw, contains('name="data"'));
      expect(raw, contains('application/json'));
      expect(raw, contains('"type":"ARIZA"'));
      expect(raw, contains('"category":"ALTYAPI_YOL"'));
      expect(raw, contains('"lat":39.7467'));
      expect(receipt.id, '7');
      expect(receipt.urgency, 4);
      expect(receipt.department, 'Fen İşleri');
    });
  });

  group('Bildir ekranı', () {
    testWidgets('asistanın doldurduğu form gösterilir ve konumla gönderilir', (
      tester,
    ) async {
      _tallPhone(tester);
      final services = AppServices(
        config: ServerConfig(deviceId: 'test-cihaz'),
        location: _FakeLocation(_erzincan),
      );
      final reports = _FakeReports();
      await tester.pumpWidget(_host(services, ReportPage(repository: reports)));
      await tester.pump();

      services.navigator.open(
        AppTab.report,
        prefill: {
          'type': 'ARIZA',
          'category': 'AYDINLATMA',
          'description': 'Hükümet Caddesi\'nde sokak lambası yanmıyor',
        },
      );
      await tester.pump();

      expect(find.text('Asistan formu sizin için doldurdu'), findsOneWidget);
      expect(
        find.text('Hükümet Caddesi\'nde sokak lambası yanmıyor'),
        findsOneWidget,
      );
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Aydınlatma'),
      );
      expect(chip.selected, isTrue);
      expect(find.textContaining('Konumunuz ihbara eklenecek'), findsOneWidget);

      await tester.ensureVisible(find.text('İhbarı gönder'));
      await tester.tap(find.text('İhbarı gönder'));
      await tester.pump();
      await tester.pump();

      expect(reports.sent, hasLength(1));
      final (draft, at) = reports.sent.single;
      expect(draft.type, ReportType.ariza);
      expect(draft.category?.code, 'AYDINLATMA');
      expect(at, _erzincan);
      expect(find.text('İhbarınız alındı'), findsOneWidget);
      expect(find.text('Takip numarası: #42'), findsOneWidget);
    });

    testWidgets('sunucu hazır değilse yazılanlar silinmez, hata gösterilir', (
      tester,
    ) async {
      _tallPhone(tester);
      final services = AppServices(
        config: ServerConfig(deviceId: 'test-cihaz'),
        location: _FakeLocation(),
      );
      await tester.pumpWidget(
        _host(
          services,
          ReportPage(
            repository: _FakeReports(
              fail: ApiException('yok', statusCode: 404),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Parkta çöp birikti');
      await tester.pump();
      await tester.ensureVisible(find.text('İhbarı gönder'));
      await tester.tap(find.text('İhbarı gönder'));
      await tester.pump();
      await tester.pump();

      expect(find.text('İhbar gönderilemedi'), findsOneWidget);
      expect(find.text('Parkta çöp birikti'), findsOneWidget);
      expect(find.text('153 Alo Belediye\'yi ara'), findsOneWidget);
    });

    testWidgets('asistanın ihbar butonu Bildir sekmesine ön bilgiyi taşır', (
      tester,
    ) async {
      final services = AppServices(
        config: ServerConfig(deviceId: 'test-cihaz'),
      );
      final reply = ChatMessage.fromReply({
        'reply': 'Formu hazırladım, kontrol edip gönderin.',
        'actions': [
          {
            'type': 'NAVIGATE',
            'label': 'İhbar formunu aç',
            'payload': {
              'screen': 'REPORT_FORM',
              'prefill': {
                'type': 'IHBAR',
                'category': 'KAR_BUZLANMA',
                'description': 'Okul önü buz tuttu',
              },
            },
          },
        ],
      });
      await tester.pumpWidget(
        _host(services, AssistantPage(repository: _FakeAssistant(reply))),
      );
      await tester.enterText(find.byType(TextField), 'Okul önü buz tuttu');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('İhbar formunu aç'));
      expect(services.navigator.takeTab(), AppTab.report);
      expect(services.navigator.takePrefill(AppTab.report), {
        'type': 'IHBAR',
        'category': 'KAR_BUZLANMA',
        'description': 'Okul önü buz tuttu',
      });
    });
  });
}
