import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/data/tools.dart';

void main() {
  // Bu bağlama testlerde gerçek internet isteklerini engeller (hepsi HTTP 400 döner).
  // Böylece "internet yokken" durumunu test ederiz: her araç örnek veriyle JSON dönmeli.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Asistan için 11 araç tanımlı, Gemini biçiminde', () {
    final decl = geminiFunctionDeclarations()['functionDeclarations'] as List;
    expect(decl, hasLength(11));
    expect(decl.map((d) => d['name']), containsAll(['getWeather', 'getEarthquakes', 'getEvents']));
  });

  for (final tool in cityTools) {
    test('${tool.name}: internet yokken de JSON döner, çökmez', () async {
      final result = await runCityTool(tool.name);
      expect(result.containsKey('hata'), isFalse, reason: '$result');
      expect(() => jsonEncode(result), returnsNormally);
    });
  }

  test('Bilinmeyen araç hata yerine açıklayıcı JSON döner', () async {
    expect(await runCityTool('yok'), containsPair('hata', 'Bilinmeyen araç: yok'));
  });
}
