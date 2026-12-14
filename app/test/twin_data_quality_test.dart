import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_app/features/panel/data/twin_models.dart';

void main() {
  test('Missing weather and road data remain unknown, not dry or free', () {
    final weather = TwinWeather.fromJson({});
    expect(weather.usable, isFalse);
    expect(weather.precip6hMm, isNull);
    expect(weather.snow6hCm, isNull);
    final road = TwinRoad.fromJson({'id': 'road'});
    expect(road.condition, 'UNKNOWN');
    expect(road.traffic, 'UNKNOWN');
    expect(TwinSnapshot.fromJson({}).mode, 'UNKNOWN');
  });

  test('Unavailable weather cannot be presented as usable', () {
    for (final source in ['STALE', 'INCOMPLETE', 'HISTORY_UNAVAILABLE']) {
      expect(TwinWeather.fromJson({'source': source, 'airTempC': 5}).usable,
          isFalse);
    }
    final fresh = TwinWeather.fromJson({
      'source': 'OPEN_METEO',
      'airTempC': 5,
      'observedAt': '2026-12-14T12:15:00Z',
      'precip6hMm': 0,
    });
    expect(fresh.usable, isTrue);
    expect(fresh.precip6hMm, 0);
    expect(fresh.observedAt, DateTime.utc(2026, 12, 14, 12, 15));
  });

  test('Assembly capacity does not fill unknown shelter capacity or gap', () {
    final totals = QuakeTotals.fromJson({
      'knownAssemblyCapacity': 2000,
      'assemblyCapacityComplete': true,
      'shelterCapacity': null,
      'shelterGap': null,
    });
    expect(totals.knownAssemblyCapacity, 2000);
    expect(totals.assemblyCapacityComplete, isTrue);
    expect(totals.shelterCapacity, isNull);
    expect(totals.shelterGap, isNull);
  });
}
