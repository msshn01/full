import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/data/earthquakes.dart';

Earthquake _q(double lat, double lng, double mag, Duration ago) => Earthquake(
      id: 'x', place: 'Test', province: 'Test', lat: lat, lng: lng,
      depthKm: 7, magnitude: mag, time: DateTime.now().subtract(ago),
    );

void main() {
  test('Erzincan merkezden Tercan ~76 km, Ankara ~570 km (kuş uçuşu)', () {
    expect(distanceFromCityKm(39.78, 40.38), closeTo(76, 5));
    expect(distanceFromCityKm(39.93, 32.85), closeTo(570, 15));
  });

  test('Yakında ve son 24 saatte M≥4 varsa uyarı verir', () {
    final d = EarthquakeData(updatedAt: DateTime.now(), all: [_q(39.78, 40.38, 4.6, const Duration(hours: 2))]);
    expect(d.recentNearAlert?.magnitude, 4.6);
  });

  test('Uzaktaki büyük deprem ya da eski deprem uyarı vermez', () {
    final far = EarthquakeData(updatedAt: DateTime.now(), all: [_q(36.1, 30.9, 5.2, const Duration(hours: 1))]);
    final old = EarthquakeData(updatedAt: DateTime.now(), all: [_q(39.78, 40.38, 4.8, const Duration(days: 2))]);
    expect(far.recentNearAlert, isNull);
    expect(old.recentNearAlert, isNull);
    expect(far.significant, hasLength(1));
  });

  test('Örnek veri Erzincan çevresini ve Türkiye genelini doldurur', () {
    final s = sampleEarthquakes();
    expect(s.isSample, isTrue);
    expect(s.near, isNotEmpty);
    expect(s.significant, isNotEmpty);
    expect(s.toJson()['kaynak'], 'AFAD');
  });
}
