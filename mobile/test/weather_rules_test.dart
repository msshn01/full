import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/data/weather.dart';

/// Buzlanma/kar uyarı kurallarının testleri. Çalıştırma: `flutter test`
WeatherData _weather({
  double temp = 5,
  double feels = 5,
  int humidity = 50,
  double precip = 0,
  double snow = 0,
  double wind = 5,
  int code = 1,
  double nextHoursTemp = 5,
  int nextHoursRain = 0,
  double todaySnow = 0,
}) {
  final now = DateTime(2026, 12, 14, 8);
  return WeatherData(
    updatedAt: now,
    current: CurrentWeather(
      temperature: temp, feelsLike: feels, humidity: humidity,
      precipitation: precip, snowfall: snow, windSpeed: wind, code: code,
    ),
    hourly: [
      for (var i = 0; i < 24; i++)
        HourlyWeather(time: now.add(Duration(hours: i)), temperature: nextHoursTemp, precipProbability: nextHoursRain, code: 3),
    ],
    daily: [
      DailyWeather(date: now, min: 0, max: 5, precipSum: 0, snowSum: todaySnow, precipProbability: 0, code: 3),
    ],
  );
}

List<String> _titles(WeatherData w) => iceWarnings(w).map((e) => e.title).toList();

void main() {
  test('Ilık ve kuru havada uyarı yok', () {
    expect(iceWarnings(_weather()), isEmpty);
  });

  test('Sıfıra yakın + nemli → Buzlanma riski (tehlike)', () {
    final w = iceWarnings(_weather(temp: 0, humidity: 95));
    expect(w.first.title, 'Buzlanma riski');
    expect(w.first.level, WarningLevel.danger);
  });

  test('Önümüzdeki saatlerde eksi + yağış → Buzlanma bekleniyor', () {
    expect(_titles(_weather(nextHoursTemp: -2, nextHoursRain: 60)), contains('Buzlanma bekleniyor'));
  });

  test('Şu an buzlanma riski varsa "bekleniyor" ayrıca eklenmez', () {
    final t = _titles(_weather(temp: -1, precip: 0.5, nextHoursTemp: -3, nextHoursRain: 80));
    expect(t, contains('Buzlanma riski'));
    expect(t, isNot(contains('Buzlanma bekleniyor')));
  });

  test('Kar yağıyorsa ya da bugün ≥1 cm kar → Kar yağışı', () {
    expect(_titles(_weather(code: 73)), contains('Kar yağışı'));
    expect(_titles(_weather(todaySnow: 4)), contains('Kar yağışı'));
  });

  test('Hissedilen ≤ -10 → Aşırı soğuk', () {
    expect(_titles(_weather(feels: -12)), contains('Aşırı soğuk'));
  });

  test('Rüzgâr ≥ 50 km/sa → Kuvvetli rüzgâr', () {
    expect(_titles(_weather(wind: 55)), contains('Kuvvetli rüzgâr'));
  });

  test('Örnek veri (internet yokken) uyarı üretir ve çökmez', () {
    final sample = sampleWeather();
    expect(sample.isSample, isTrue);
    expect(sample.daily, hasLength(7));
    expect(iceWarnings(sample), isNotEmpty);
    expect(sample.toJson()['konum'], 'Erzincan');
  });
}
