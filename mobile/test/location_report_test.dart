import 'dart:convert';
import 'dart:typed_data';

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

  ReportPrediction? prediction;
  List<MyReport> myReports = const [];

  @override
  Future<ReportReceipt> submit(ReportDraft draft, {GeoPoint? at}) async {
    if (fail != null) throw fail!;
    sent.add((draft, at));
    return const ReportReceipt(id: '42', urgency: 3);
  }

  @override
  Future<ReportPrediction?> classify(String text, {GeoPoint? at}) async =>
      prediction;

  @override
  Future<List<MyReport>> mine() async {
    if (fail != null) throw fail!;
    return myReports;
  }

  List<MyReport> nearbyReports = const [];
  bool nearbyFails = false;
  final nearbyCalls = <String>[];

  @override
  Future<List<MyReport>> nearby(ReportCategory category, GeoPoint at) async {
    nearbyCalls.add(category.code);
    if (nearbyFails) throw Exception('sunucu yok');
    return nearbyReports;
  }

  ApiException? supportFail;
  final supported = <String>[];

  @override
  Future<MyReport?> support(String id) async {
    if (supportFail != null) throw supportFail!;
    supported.add(id);
    final r = nearbyReports.firstWhere((r) => r.id == id);
    return MyReport(
      id: r.id,
      category: r.category,
      description: '',
      status: r.status,
      supportCount: r.supportCount + 1,
    );
  }
}

/// Yakında açık bir çukur ihbarı (başkasının: açıklaması boş gelir).
MyReport _pothole({
  String id = '9',
  ReportStatus status = ReportStatus.inProgress,
  String description = '',
}) => MyReport(
  id: id,
  category: ReportCategory.fromCode('ALTYAPI_YOL'),
  description: description,
  status: status,
  supportCount: 2,
);

/// Bildir ekranını konumla açar ve "Yol / altyapı" kutusunu seçer.
Future<void> _pickPothole(WidgetTester tester, _FakeReports reports) async {
  _tallPhone(tester);
  final services = AppServices(
    config: ServerConfig(deviceId: 'test-cihaz'),
    location: _FakeLocation(_erzincan),
  );
  await tester.pumpWidget(_host(services, ReportPage(repository: reports)));
  await tester.pump();
  await tester.enterText(find.byType(TextField), 'Yolda büyük çukur var');
  await tester.tap(find.text('Yol / altyapı'));
  await tester.pump();
  await tester.pump(
    const Duration(milliseconds: 800),
  ); // kartın açılış animasyonu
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

final _pngPixel = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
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

  group('İhbar sunucu istemcisi', () {
    test('fotoğraf multipart\'a photo olarak eklenir', () async {
      late http.Request sent;
      final api = _api((req) async {
        sent = req;
        return _json({'id': 8});
      });
      await ServerReportRepository(api).submit(
        ReportDraft(
          description: 'Kaldırıma masa koymuşlar',
          category: ReportCategory.fromCode('CEVRE_DUZENI'),
          photo: Uint8List.fromList([1, 2, 3]),
        ),
      );
      final raw = latin1.decode(sent.bodyBytes);
      expect(raw, contains('name="photo"; filename="ihbar.jpg"'));
      expect(raw, contains('image/jpeg'));
      expect(raw, contains('"category":"CEVRE_DUZENI"'));
    });

    test('classify cevabı tahmine çevrilir, hata olursa null', () async {
      final ok = ServerReportRepository(
        _api(
          (req) async => _json({
            'category': 'AYDINLATMA',
            'urgency': 2,
            'department': 'Aras EDAŞ (Alo 186)',
            'confidence': 0.91,
            'source': 'MODEL',
          }),
        ),
      );
      final p = await ok.classify('Sokak lambası yanmıyor');
      expect(p?.category.label, 'Aydınlatma');
      expect(p?.urgency, 2);
      expect(p?.sourceLabel, 'kendi modelimiz');

      final down = ServerReportRepository(
        _api((req) async => http.Response('', 500)),
      );
      expect(await down.classify('Sokak lambası yanmıyor'), isNull);
    });

    test('Bildirimlerim listesi okunur', () async {
      late http.Request sent;
      final repo = ServerReportRepository(
        _api((req) async {
          sent = req;
          return _json([
            {
              'id': 3,
              'category': 'ALTYAPI_YOL',
              'description': 'Çukur',
              'status': 'IN_PROGRESS',
              'urgency': 3,
              'createdAt': '2026-12-14T15:00:00Z',
            },
            {'bozuk': true},
          ]);
        }),
      );
      final list = await repo.mine();
      expect(sent.url.queryParameters['mine'], 'true');
      expect(list, hasLength(1));
      expect(list.single.status, ReportStatus.inProgress);
      expect(list.single.category?.code, 'ALTYAPI_YOL');
    });

    test(
      'yakındaki ihbarlar: near, radius, category gider; hata olursa boş',
      () async {
        late http.Request sent;
        final repo = ServerReportRepository(
          _api((req) async {
            sent = req;
            return _json([
              {
                'id': 9,
                'category': 'ALTYAPI_YOL',
                'status': 'RECEIVED',
                'supportCount': 2,
              },
            ]);
          }),
        );
        final list = await repo.nearby(
          ReportCategory.fromCode('ALTYAPI_YOL')!,
          _erzincan,
        );
        expect(sent.url.queryParameters['near'], '39.7467,39.4914');
        expect(sent.url.queryParameters['radius'], '100');
        expect(sent.url.queryParameters['category'], 'ALTYAPI_YOL');
        expect(list.single.peopleCount, 3);
        expect(list.single.isMine, isFalse);

        final down = ServerReportRepository(
          _api((req) async => http.Response('', 500)),
        );
        expect(
          await down.nearby(ReportCategory.fromCode('ALTYAPI_YOL')!, _erzincan),
          isEmpty,
        );
      },
    );

    test('destek: POST /support, güncel ihbar döner; hata fırlatır', () async {
      late http.Request sent;
      final repo = ServerReportRepository(
        _api((req) async {
          sent = req;
          return _json({'id': 9, 'status': 'RECEIVED', 'supportCount': 3});
        }),
      );
      final r = await repo.support('9');
      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/reports/9/support');
      expect(sent.headers['X-Device-Id'], 'test-cihaz');
      expect(r?.supportCount, 3);

      final down = ServerReportRepository(
        _api((req) async => http.Response('', 500)),
      );
      expect(down.support('9'), throwsA(isA<ApiException>()));
    });

    test('tür kategoriden çıkar', () {
      expect(ReportCategory.fromCode('SOSYAL_YARDIM')!.type, ReportType.yardim);
      expect(ReportCategory.fromCode('AYDINLATMA')!.type, ReportType.ariza);
      expect(ReportCategory.fromCode('ENKAZ')!.type, ReportType.acil);
      expect(ReportCategory.fromCode('COP_CEVRE')!.type, ReportType.ihbar);
    });
  });

  group('Bildir ekranı', () {
    testWidgets(
      'kutudan kategori seçilir, fotoğraf eklenir, tahmin gösterilir',
      (tester) async {
        _tallPhone(tester);
        final services = AppServices(
          config: ServerConfig(deviceId: 'test-cihaz'),
          location: _FakeLocation(_erzincan),
        );
        final reports = _FakeReports()
          ..prediction = ReportPrediction(
            category: ReportCategory.fromCode('COP_CEVRE')!,
            urgency: 2,
            department: 'Belediye - Temizlik İşleri',
            source: 'MODEL',
          );
        await tester.pumpWidget(
          _host(
            services,
            ReportPage(repository: reports, pickPhoto: (_) async => _pngPixel),
          ),
        );
        await tester.pump();

        // Tür sorulmuyor; kategoriler ikonlu kutular.
        expect(find.text('Tür'), findsNothing);
        expect(find.text('Kaldırım işgali'), findsOneWidget);

        await tester.enterText(
          find.byType(TextField),
          'Konteyner taştı, çöpler yolda',
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(find.text('Otomatik tahmin: Çöp / çevre'), findsOneWidget);
        expect(find.text('Kaynak: kendi modelimiz'), findsOneWidget);
        expect(find.text('önerilen'), findsOneWidget);

        await tester.tap(find.text('Seç'));
        await tester.pump();
        await tester.tap(find.text('Galeriden'));
        await tester.pump();
        expect(find.text('Fotoğraf eklendi'), findsOneWidget);

        await tester.ensureVisible(find.text('İhbarı gönder'));
        await tester.tap(find.text('İhbarı gönder'));
        await tester.pump();
        await tester.pump();

        final (draft, _) = reports.sent.single;
        expect(draft.category?.code, 'COP_CEVRE');
        expect(draft.type, ReportType.ihbar);
        expect(draft.photo, _pngPixel);
        expect(find.text('Durumunu takip et'), findsOneWidget);
      },
    );

    testWidgets('yakında açık ihbar varsa "Ben de yaşıyorum" kartı çıkar', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final reports = _FakeReports()..nearbyReports = [_pothole()];
      await _pickPothole(tester, reports);

      expect(reports.nearbyCalls, ['ALTYAPI_YOL']);
      expect(find.text('Bu sorun yakınında bildirilmiş'), findsOneWidget);
      expect(find.text('Yol / altyapı · 3 kişi · İnceleniyor'), findsOneWidget);
      expect(
        find.text('Farklı bir sorunsa aşağıdan ihbarını gönderebilirsin.'),
        findsOneWidget,
      );
      expect(
        tester
            .getSize(find.widgetWithText(FilledButton, 'Ben de yaşıyorum'))
            .height,
        greaterThanOrEqualTo(56),
      );
      await tester.ensureVisible(find.text('Ben de yaşıyorum'));
      await tester.pump();
      expect(
        find.bySemanticsLabel(RegExp('^Ben de yaşıyorum')),
        findsOneWidget,
      );
      semantics.dispose();

      // Aynı kategori ve konumda tekrar sorulmaz.
      await tester.enterText(
        find.byType(TextField),
        'Yolda büyük çukur var, derin',
      );
      await tester.pump();
      expect(reports.nearbyCalls, hasLength(1));

      await tester.ensureVisible(find.text('Ben de yaşıyorum'));
      await tester.tap(find.text('Ben de yaşıyorum'));
      await tester.pump();
      await tester.pump();

      expect(reports.supported, ['9']);
      expect(reports.sent, isEmpty);
      expect(find.text('Desteğin eklendi'), findsOneWidget);
      expect(find.text('Bu sorunu toplam 4 kişi bildirdi'), findsOneWidget);

      await tester.tap(find.text('Yeni ihbar'));
      await tester.pump();
      expect(find.text('Ne oldu?'), findsOneWidget);
      expect(find.text('Yolda büyük çukur var, derin'), findsNothing);
    });

    for (final (name, list) in [
      ('çözülmüş ihbar', [_pothole(status: ReportStatus.resolved)]),
      ('kendi ihbarı', [_pothole(description: 'Benim yazdığım çukur')]),
      ('boş liste', <MyReport>[]),
    ]) {
      testWidgets('$name için kart çıkmaz', (tester) async {
        final reports = _FakeReports()..nearbyReports = list;
        await _pickPothole(tester, reports);
        expect(reports.nearbyCalls, ['ALTYAPI_YOL']);
        expect(find.text('Bu sorun yakınında bildirilmiş'), findsNothing);
      });
    }

    testWidgets('güvenlik gibi kategorilerde yakındaki ihbar sorulmaz', (
      tester,
    ) async {
      _tallPhone(tester);
      final reports = _FakeReports()..nearbyReports = [_pothole()];
      final services = AppServices(
        config: ServerConfig(deviceId: 'test-cihaz'),
        location: _FakeLocation(_erzincan),
      );
      await tester.pumpWidget(_host(services, ReportPage(repository: reports)));
      await tester.pump();
      for (final label in ['Güvenlik', 'Sosyal yardım', 'Diğer']) {
        await tester.tap(find.text(label));
        await tester.pump();
      }
      expect(reports.nearbyCalls, isEmpty);
      expect(find.text('Bu sorun yakınında bildirilmiş'), findsNothing);
    });

    testWidgets('yakındaki ihbar sorgusu hata verirse form normal çalışır', (
      tester,
    ) async {
      final reports = _FakeReports()..nearbyFails = true;
      await _pickPothole(tester, reports);
      expect(find.text('Bu sorun yakınında bildirilmiş'), findsNothing);

      await tester.ensureVisible(find.text('İhbarı gönder'));
      await tester.tap(find.text('İhbarı gönder'));
      await tester.pump();
      await tester.pump();
      expect(reports.sent.single.$1.category?.code, 'ALTYAPI_YOL');
      expect(find.text('İhbarınız alındı'), findsOneWidget);
    });

    testWidgets('destek gönderilemezse yazılanlar silinmez', (tester) async {
      final reports = _FakeReports()
        ..nearbyReports = [_pothole()]
        ..supportFail = ApiException('yok');
      await _pickPothole(tester, reports);

      await tester.ensureVisible(find.text('Ben de yaşıyorum'));
      await tester.tap(find.text('Ben de yaşıyorum'));
      await tester.pump();
      await tester.pump();

      expect(
        find.text(
          'Destek gönderilemedi, ihbarını normal şekilde gönderebilirsin.',
        ),
        findsOneWidget,
      );
      expect(find.text('Yolda büyük çukur var'), findsOneWidget);
      expect(find.text('Desteğin eklendi'), findsNothing);
      // İhbar yine gönderilebilir.
      await tester.ensureVisible(find.text('İhbarı gönder'));
      await tester.tap(find.text('İhbarı gönder'));
      await tester.pump();
      await tester.pump();
      expect(reports.sent, hasLength(1));
    });

    testWidgets('Bildirimlerim durumlarla listelenir', (tester) async {
      _tallPhone(tester);
      final services = AppServices(
        config: ServerConfig(deviceId: 'test-cihaz'),
        location: _FakeLocation(),
      );
      final reports = _FakeReports()
        ..myReports = [
          MyReport(
            id: '5',
            category: ReportCategory.fromCode('AYDINLATMA'),
            description: 'Lamba yanmıyor',
            status: ReportStatus.resolved,
          ),
          MyReport(
            id: '6',
            category: ReportCategory.fromCode('ALTYAPI_YOL'),
            description: 'Çukur var',
            status: ReportStatus.inProgress,
          ),
        ];
      await tester.pumpWidget(_host(services, ReportPage(repository: reports)));
      await tester.pump();
      await tester.tap(find.text('Bildirimlerim · durum takibi'));
      await tester.pumpAndSettle();

      expect(find.text('2 ihbar · 1 tanesi devam ediyor'), findsOneWidget);
      expect(find.text('Lamba yanmıyor'), findsOneWidget);
      expect(find.text('Çözüldü'), findsWidgets);
      expect(find.text('İnceleniyor'), findsWidgets);
    });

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
      expect(
        tester.getSemantics(find.bySemanticsLabel('Aydınlatma')),
        isSemantics(isSelected: true, isButton: true),
      );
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
