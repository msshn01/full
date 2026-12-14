import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/data/air_quality.dart';
import 'package:sehir_asistan/data/news.dart';
import 'package:sehir_asistan/data/outages.dart';
import 'package:sehir_asistan/data/roads.dart';
import 'package:sehir_asistan/data/weather.dart';

WeatherData _w({double snow = 0, double min = 2, int rain = 0, int code = 3}) {
  final now = DateTime(2026, 12, 14, 12);
  return WeatherData(
    updatedAt: now,
    current: CurrentWeather(temperature: 2, feelsLike: 0, humidity: 60, precipitation: 0, snowfall: 0, windSpeed: 5, code: code),
    hourly: const [],
    daily: [DailyWeather(date: now, min: min, max: 5, precipSum: 0, snowSum: snow, precipProbability: rain, code: code)],
  );
}

void main() {
  group('Yol durumu kuralı', () {
    test('Kuru havada yollar örnek durumda kalır (açık)', () {
      final r = applyWeatherRule(seedRoads(), _w());
      expect(r.every((x) => x.status == RoadStatus.open), isTrue);
    });

    test('Kar yağışında geçitler zincir uyarısına geçer', () {
      final r = applyWeatherRule(seedRoads(), _w(snow: 3));
      final pass = r.firstWhere((x) => x.isPass);
      expect(pass.status, RoadStatus.caution);
      expect(pass.note, contains('Zincir'));
      expect(pass.weatherAdjusted, isTrue);
    });

    test('Soğuk + yağış ihtimali → buzlanma dikkati', () {
      final r = applyWeatherRule(seedRoads(), _w(min: -5, rain: 70));
      expect(r.every((x) => x.status == RoadStatus.caution), isTrue);
    });

    test('Hava verisi yoksa (null) yollar olduğu gibi kalır, çökmez', () {
      expect(applyWeatherRule(seedRoads(), null), hasLength(seedRoads().length));
    });
  });

  test('Hava kalitesi kategorileri (Türkiye HKİ ile aynı aralıklar)', () {
    expect(AqiCategory.of(30), AqiCategory.good);
    expect(AqiCategory.of(65), AqiCategory.moderate);
    expect(AqiCategory.of(120), AqiCategory.sensitive);
    expect(AqiCategory.of(180), AqiCategory.unhealthy);
    expect(AqiCategory.of(250), AqiCategory.veryUnhealthy);
    expect(AqiCategory.of(400), AqiCategory.hazardous);
  });

  test('Kesintiler: demo hangi saatte olursa olsun biri "şu an sürüyor"', () async {
    final d = await getOutages();
    expect(d.ongoing, hasLength(1));
    expect(d.planned, isNotEmpty);
  });

  test('RSS: başlıktan kaynak ayrılır, tarih okunur', () {
    const xml = '''<rss><channel><item>
      <title>Erzincan'da kar yağışı - Örnek Gazete</title>
      <link>https://example.com/haber</link>
      <pubDate>Mon, 14 Dec 2026 04:06:00 GMT</pubDate>
      <source url="https://example.com">Örnek Gazete</source>
    </item></channel></rss>''';
    final items = parseRss(xml);
    expect(items, hasLength(1));
    expect(items.first.title, "Erzincan'da kar yağışı");
    expect(items.first.source, 'Örnek Gazete');
    expect(items.first.published.toUtc(), DateTime.utc(2026, 12, 14, 4, 6));
  });
}
