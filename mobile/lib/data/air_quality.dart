import 'package:flutter/foundation.dart';

import 'cache.dart';
import 'city.dart';
import 'http_json.dart';

/// Hava kalitesi. Kaynak: Open-Meteo Air Quality (anahtarsız).
/// İndeks: ABD AQI ölçeği (Türkiye'nin Hava Kalitesi İndeksi de aynı kategorileri kullanır).
class AirQualityData {
  AirQualityData({
    required this.aqi,
    required this.pm25,
    required this.pm10,
    required this.worstLaterToday,
    required this.updatedAt,
    this.isSample = false,
  });

  final int aqi;
  final double pm25; // μg/m³
  final double pm10; // μg/m³
  /// Günün geri kalanındaki en kötü saat (yoksa null).
  final ({DateTime time, int aqi})? worstLaterToday;
  final DateTime updatedAt;
  final bool isSample;

  AqiCategory get category => AqiCategory.of(aqi);

  Map<String, dynamic> toJson() => {
        'konum': City.name,
        'ornekVeri': isSample,
        'guncelleme': updatedAt.toIso8601String(),
        'indeks': aqi,
        'durum': category.label,
        'oneri': category.advice,
        'pm25': pm25,
        'pm10': pm10,
        if (worstLaterToday != null)
          'bugunEnKotu': {'saat': worstLaterToday!.time.toIso8601String(), 'indeks': worstLaterToday!.aqi},
      };
}

/// Hava kalitesi kategorileri ve vatandaşa öneri.
enum AqiCategory {
  good('İyi', 'Hava temiz. Dışarıda vakit geçirebilirsiniz.'),
  moderate('Orta', 'Çok hassas kişiler uzun süreli ağır egzersizden kaçınabilir.'),
  sensitive('Hassas gruplar için sağlıksız',
      'Yaşlılar, çocuklar, astım ve kalp hastaları dışarıda uzun süre kalmasın.'),
  unhealthy('Sağlıksız', 'Herkes dışarıdaki ağır aktiviteyi azaltsın. Hassas kişiler içeride kalsın.'),
  veryUnhealthy('Çok sağlıksız', 'Dışarı çıkmayın. Pencereleri kapalı tutun.'),
  hazardous('Tehlikeli', 'Dışarı çıkmayın. Sağlık sorununuz varsa 112\'yi arayın.');

  const AqiCategory(this.label, this.advice);
  final String label;
  final String advice;

  static AqiCategory of(int aqi) {
    if (aqi <= 50) return good;
    if (aqi <= 100) return moderate;
    if (aqi <= 150) return sensitive;
    if (aqi <= 200) return unhealthy;
    if (aqi <= 300) return veryUnhealthy;
    return hazardous;
  }
}

final _cache = TimedCache<AirQualityData>(const Duration(minutes: 30));

/// Asistan aracı: `getAirQuality`. Önbellekli (30 dk).
Future<AirQualityData> getAirQuality({bool forceRefresh = false}) {
  return _cache.get(_fetch, forceRefresh: forceRefresh);
}

Future<AirQualityData> _fetch() async {
  final uri = Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
    'latitude': '${City.lat}',
    'longitude': '${City.lng}',
    'timezone': City.timezone,
    'forecast_days': '1',
    'current': 'pm2_5,pm10,us_aqi',
    'hourly': 'us_aqi',
  });
  try {
    final j = await getJson(uri);
    final c = j['current'] as Map<String, dynamic>;
    final h = j['hourly'] as Map<String, dynamic>;

    final now = DateTime.now();
    ({DateTime time, int aqi})? worst;
    final times = h['time'] as List;
    final values = h['us_aqi'] as List;
    for (var i = 0; i < times.length; i++) {
      final t = DateTime.parse(times[i] as String);
      final v = values[i];
      if (v is! num || !t.isAfter(now)) continue;
      if (worst == null || v > worst.aqi) worst = (time: t, aqi: v.round());
    }

    return AirQualityData(
      aqi: (c['us_aqi'] as num).round(),
      pm25: (c['pm2_5'] as num).toDouble(),
      pm10: (c['pm10'] as num).toDouble(),
      worstLaterToday: worst,
      updatedAt: now,
    );
  } catch (e) {
    debugPrint('getAirQuality: ağ hatası, örnek veri kullanılıyor ($e)');
    return sampleAirQuality();
  }
}

/// Kış akşamı soba/kalorifer dumanıyla kötüleşen tipik bir Erzincan günü.
AirQualityData sampleAirQuality() {
  final now = DateTime.now();
  return AirQualityData(
    isSample: true,
    aqi: 68,
    pm25: 21,
    pm10: 34,
    worstLaterToday: (time: DateTime(now.year, now.month, now.day, 20), aqi: 112),
    updatedAt: now,
  );
}
