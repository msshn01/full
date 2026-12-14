import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/app/app.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Kayıt: boş gönderilince hata, doğru bilgiyle ana sayfaya geçer', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final state = AppState();
    await state.load();
    await tester.pumpWidget(SehirAsistanApp(state: state));
    await tester.pump();

    final submit = find.text('Kayıt ol ve devam et');
    expect(submit, findsOneWidget);

    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Adınızı yazın.'), findsOneWidget);
    expect(find.text('Telefon numaranızı yazın.'), findsOneWidget);
    expect(find.text('Devam etmek için onay kutusunu işaretleyin.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Ayşe Yılmaz');
    await tester.enterText(find.byType(TextFormField).at(1), '05321234567');
    await tester.pump();
    expect(tester.widget<EditableText>(find.byType(EditableText).at(1)).controller.text, '0532 123 45 67'); // yazarken biçimlendi

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(state.user?.phone, '5321234567');
    expect(find.text('Kayıt ol ve devam et'), findsNothing);
    expect(find.textContaining('Ayşe'), findsWidgets); // ana sayfa selamlaması
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_phone'), '5321234567');
  });

  testWidgets('Kriz modunda kayıt ekranı atlanır', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final state = AppState();
    await state.load();
    state.setCityMode(CityMode.crisis);
    await tester.pumpWidget(SehirAsistanApp(state: state));
    await tester.pump();
    expect(find.text('Kayıt ol ve devam et'), findsNothing);
  });
}
