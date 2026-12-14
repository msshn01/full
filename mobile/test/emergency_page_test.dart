import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/app/app.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:sehir_asistan/features/emergency/mesh/fake_mesh_link.dart';
import 'package:sehir_asistan/features/emergency/mesh/mesh_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Acil sekmesi: karta bağlanır, YARDIM İSTE formu açılır ve gönderir', (tester) async {
    SharedPreferences.setMockInitialValues({'user_name': 'Emir Kaya', 'user_phone': '5321234567'});
    tester.view.physicalSize = const Size(1080, 2280);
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
    expect(find.text('Acil Durum ve Kriz Merkezi'), findsOneWidget);
    expect(find.text('Karta bağlı değil'), findsOneWidget);

    await tester.tap(find.text('Karta bağlan'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.textContaining('Bağlı: ACIL-DEMO-BINA'), findsOneWidget);

    await tester.tap(find.text('YARDIM İSTE'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100)); // alt sayfa açılış animasyonu
    }
    expect(find.text('Yardım iste'), findsOneWidget);
    await tester.ensureVisible(find.text('Yaralıyım'));
    await tester.pump();
    await tester.tap(find.text('Yaralıyım'));
    await tester.pump();
    await tester.ensureVisible(find.text('YARDIM ÇAĞRISI GÖNDER'));
    await tester.tap(find.text('YARDIM ÇAĞRISI GÖNDER'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(mesh.mySos?.delivered, isTrue);
    expect(mesh.networkAcil, isTrue);
    // Aktif SOS varken ana buton "güncelle"ye, ikinci buton "Kurtarıldım"a döner.
    expect(find.text('YARDIM ÇAĞRINI GÜNCELLE'), findsOneWidget);
    expect(find.text('Kurtarıldım'), findsOneWidget);

    fake.cancelPending();
    mesh.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
