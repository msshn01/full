import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/app/app.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _closeButtons() => find.byWidgetPredicate(
  (w) =>
      w is IconButton &&
      (w.tooltip == 'Duyuruyu kapat' || w.tooltip == 'Uyarıyı kapat'),
);

void main() {
  testWidgets(
    'Ana sayfada tek uyarı görünür, kapatılan geri gelmez, sonraki açılışta tekrar çıkmaz',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'user_name': 'Emir Kaya',
        'user_phone': '5321234567',
      });
      tester.view.physicalSize = const Size(1080, 2280);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final state = AppState();
      await state.load();
      await tester.pumpWidget(SehirAsistanApp(state: state));
      await tester.pump(const Duration(milliseconds: 500));
      // Veri gelince uyarı kutusu açılarak belirir; animasyonun bitmesini bekle.
      await tester.pump(const Duration(milliseconds: 500));

      // Örnek veride bir hava uyarısı ve iki duyuru var; ekranda yalnızca en önemlisi görünür.
      expect(find.text('Buzlanma riski'), findsOneWidget);
      expect(find.text('Kar ve buzlanma uyarısı'), findsNothing);
      expect(find.text('Kış dönemi sosyal yardım başvuruları'), findsNothing);
      expect(_closeButtons(), findsOneWidget);

      // Kapatınca sıradaki tek uyarı gelir, kapatılan geri gelmez.
      Future<void> closeShown() async {
        // Düğmeyi ekranın ortasına getir (üstteki başlığın altında kalmasın).
        Scrollable.ensureVisible(
          tester.element(_closeButtons()),
          alignment: 0.5,
        );
        await tester.pump();
        await tester.tap(_closeButtons());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }

      await closeShown();
      expect(find.text('Buzlanma riski'), findsNothing);
      expect(find.text('Kar ve buzlanma uyarısı'), findsOneWidget);
      expect(_closeButtons(), findsOneWidget);
      await closeShown();
      expect(find.text('Kar ve buzlanma uyarısı'), findsNothing);
      // Sıradaki uyarı yine tek başına gelir.
      expect(_closeButtons(), findsOneWidget);

      // Kategori değiştirip Özet'e dönünce de kapatılan uyarı geri gelmez.
      await tester.ensureVisible(find.text('Yollar'));
      await tester.tap(find.text('Yollar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Özete dön'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Buzlanma riski'), findsNothing);
      expect(find.text('Kar ve buzlanma uyarısı'), findsNothing);
      expect(_closeButtons(), findsOneWidget);

      // Uygulama yeniden açılınca daha önce gösterilen duyurular bir daha çıkmaz.
      final next = AppState();
      await next.load();
      expect(next.canShowAlert('duyuru:seed-1'), isFalse);
      final now = DateTime.now();
      expect(
        next.canShowAlert(
          'hava:Buzlanma riski:${now.year}-${now.month}-${now.day}',
        ),
        isFalse,
      );
      // Acil duyurular her zaman gösterilir.
      expect(next.canShowAlert('duyuru:seed-1', urgent: true), isTrue);
    },
  );
}
