import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_app/core/app_navigator.dart';

void main() {
  test('NAVIGATE payload ihbar formuna önceden doldurulmuş istek üretir', () {
    final req = NavigationRequest.fromPayload({
      'screen': 'REPORT_FORM',
      'prefill': {'type': 'ARIZA', 'category': 'AYDINLATMA', 'description': 'Lamba yanmıyor'},
    })!;

    expect(req.screen, AppScreen.reportForm);
    expect(req.prefill['category'], 'AYDINLATMA');
  });

  test('bilinmeyen ekran null döner', () {
    expect(NavigationRequest.fromPayload({'screen': 'SETTINGS'}), isNull);
  });

  test('take sadece hedef ekran için isteği verir ve temizler', () {
    final nav = AppNavigator()..go(NavigationRequest(screen: AppScreen.daily, section: 'outages'));

    expect(nav.take({AppScreen.reportForm}), isNull);
    expect(nav.take({AppScreen.daily})?.section, 'outages');
    expect(nav.pending, isNull);
  });
}
