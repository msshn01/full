import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/app/app.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Ana sayfa Özet ile açılır, kategori seçilince yalnızca o kategori görünür', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'Emir Kaya',
      'user_phone': '5321234567',
    });
    // Dar ekran + Çok büyük yazı boyutu kombinasyonunda taşma olmadığını doğrula.
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState();
    await state.load();
    state.setTextSize(TextSizeOption.extraLarge);

    await tester.pumpWidget(SehirAsistanApp(state: state));
    await tester.pump(const Duration(milliseconds: 500));

    // İlk açılışta sade Özet görünümü gelir, tüm detay kartları yığılmaz
    expect(find.textContaining('Emir'), findsWidgets);
    expect(find.text('Önemli Şehir Durumu'), findsOneWidget);
    expect(find.text('Erzincan · Munzur Etekleri'), findsOneWidget);
    expect(find.text('Karayolları 159\'u ara'), findsNothing);

    // Üst kategori şeridinden "Yollar" seçilince yalnızca Yollar detayı görünür
    await tester.ensureVisible(find.text('Yollar'));
    await tester.pump();
    await tester.tap(find.text('Yollar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Özete dön'), findsOneWidget);
    expect(find.text('Yol ve geçit durumu'), findsOneWidget);
    expect(find.text('Önemli Şehir Durumu'), findsNothing);

    // Özete dön düğmesi sade ana özete geri getirir
    await tester.tap(find.text('Özete dön'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Önemli Şehir Durumu'), findsOneWidget);

    // Alt navigasyon çubuğu sekmeleri sorunsuz geçiş yapar
    await tester.tap(find.text('Asistan'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Erzincan Şehir Asistanı'), findsOneWidget);

    await tester.tap(find.text('Bildir'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Sorun ve Yardım Bildir'), findsOneWidget);

    await tester.tap(find.text('Acil'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Acil Durum ve Kriz Merkezi'), findsOneWidget);

    await tester.tap(find.text('Ana Sayfa'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Önemli Şehir Durumu'), findsOneWidget);

    // Kriz modu açılınca otomatik Acil sekmesine ve kriz bandına geçer
    state.setCityMode(CityMode.crisis, message: 'Test deprem uyarısı');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Test deprem uyarısı'), findsOneWidget);
    expect(find.text('Erzincan · KRİZ MODU'), findsOneWidget);
  });

  testWidgets('Ayarlar sayfası açılır, mahalle ve kan grubu kaydedilir', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'Ayşe Demir',
      'user_phone': '5321234567',
    });
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState();
    await state.load();

    await tester.pumpWidget(SehirAsistanApp(state: state));
    await tester.pump(const Duration(milliseconds: 400));

    // Üst çubuktaki profil/ayarlar butonuna dokun
    await tester.tap(find.byTooltip('Ayarlar ve profil'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Ayarlar ve Profil'), findsOneWidget);
    expect(find.text('Ayşe Demir'), findsOneWidget);
    expect(find.text('Acil Durum Profil Hazırlığı'), findsOneWidget);

    // Mahalle seçimi
    await tester.ensureVisible(find.text('Mahallem'));
    await tester.tap(find.text('Mahallem'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Cumhuriyet Mahallesi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.neighborhood, 'Cumhuriyet Mahallesi');

    // Kan grubu seçimi
    await tester.ensureVisible(find.text('Kan grubum'));
    await tester.tap(find.text('Kan grubum'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('A Rh+'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.bloodType, 'A Rh+');
  });
}
