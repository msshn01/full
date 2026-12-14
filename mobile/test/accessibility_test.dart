import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/app/app.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:sehir_asistan/features/accessibility/accessibility_alerts.dart';
import 'package:sehir_asistan/features/accessibility/assistive.dart';
import 'package:sehir_asistan/features/emergency/mesh/fake_mesh_link.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_controller.dart';
import 'package:sehir_asistan/features/emergency/sos/quick_sos.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final spoken = <String>[];
  final vibrations = <List<int>>[];

  setUp(() {
    spoken.clear();
    vibrations.clear();
    Assistive.debugSay = (t) async => spoken.add(t);
    Assistive.debugVibrate = (p) async => vibrations.add(p);
  });
  tearDown(() {
    Assistive.debugSay = null;
    Assistive.debugVibrate = null;
  });

  test('engelli modu seçimi ve not telefonda saklanır', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AppState();
    await a.load();
    expect(a.accessibleMode, isFalse);
    a.setDisability(DisabilityKind.motor, true);
    a.setDisability(DisabilityKind.hearing, true);
    a.setDisability(DisabilityKind.hearing, false);
    a.setDisabilityNote('  tekerlekli sandalye ');

    final b = AppState();
    await b.load();
    expect(b.disabilities, {DisabilityKind.motor});
    expect(b.accessibleMode, isTrue);
    expect(b.disabilityNote, 'tekerlekli sandalye');
    expect(accessibleSosDefaults(b).needs, disabledNeedMask);
    expect(accessibleSosDefaults(b).note, 'tekerlekli sandalye');
  });

  test('engelli modu kapalıyken SOS\'a bir şey eklenmez', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AppState();
    await a.load();
    expect(accessibleSosDefaults(a).needs, 0);
  });

  Future<AppState> pumpAlerts(WidgetTester tester, Set<DisabilityKind> kinds) async {
    SharedPreferences.setMockInitialValues({
      'disabilities': [for (final k in kinds) k.name],
    });
    final state = AppState();
    await state.load();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(
          home: AccessibilityAlerts(child: Scaffold(body: Text('içerik'))),
        ),
      ),
    );
    return state;
  }

  testWidgets('işitme: kriz açılınca titreşim ve yanıp sönen bant', (tester) async {
    final state = await pumpAlerts(tester, {DisabilityKind.hearing});
    state.setCityMode(CityMode.crisis, message: 'Deprem: toplanma alanlarına gidin');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(vibrations, [Assistive.crisisPattern]);
    expect(find.textContaining('KRİZ MODU AÇILDI'), findsOneWidget);
    expect(find.textContaining('toplanma alanlarına'), findsOneWidget);
    expect(spoken, isEmpty);

    await tester.pump(AccessibilityAlerts.flashDuration);
    expect(find.textContaining('KRİZ MODU AÇILDI'), findsNothing);
  });

  testWidgets('görme: kriz açılınca sesli okunur, titreşim yok', (tester) async {
    final state = await pumpAlerts(tester, {DisabilityKind.vision});
    state.setCityMode(CityMode.crisis, message: 'Deprem');
    await tester.pump();
    expect(spoken.single, contains('Kriz modu açıldı'));
    expect(spoken.single, contains('Deprem'));
    expect(vibrations, isEmpty);
    expect(find.textContaining('KRİZ MODU AÇILDI'), findsNothing);
  });

  testWidgets('mod kapalıyken kriz uyarısı ek bir şey yapmaz', (tester) async {
    final state = await pumpAlerts(tester, {});
    state.setCityMode(CityMode.crisis);
    await tester.pump();
    expect(spoken, isEmpty);
    expect(vibrations, isEmpty);
  });

  testWidgets('bedensel: YARDIM İSTE tek dokunuş, geri sayım sonra "Engelli birey" ile gider',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'Emir Kaya',
      'user_phone': '5321234567',
      'disabilities': ['motor'],
      'disability_note': 'tekerlekli sandalye',
    });
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState();
    await state.load();
    final fake = FakeMeshLink(delayScale: 0, simulateRescue: false);
    final mesh = MeshController.offline(link: fake);
    await tester.pumpWidget(SehirAsistanApp(state: state, mesh: mesh));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Acil'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Engelli modu açık'), findsOneWidget);

    await tester.tap(find.text('Karta bağlan'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // İptal edilince hiçbir şey gitmez.
    await tester.tap(find.text('YARDIM İSTE'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('sn içinde gidiyor'), findsOneWidget);
    await tester.tap(find.text('İPTAL'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(mesh.mySos, isNull);

    // Form açılmadan, geri sayım bitince gider.
    await tester.tap(find.text('YARDIM İSTE'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Yardım iste'), findsNothing); // ayrıntılı form açılmadı
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(mesh.mySos?.delivered, isTrue);
    expect(mesh.mySos!.needs & disabledNeedMask, disabledNeedMask);
    expect(mesh.mySos!.note, 'tekerlekli sandalye');

    fake.cancelPending();
    mesh.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
