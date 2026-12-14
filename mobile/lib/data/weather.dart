import 'package:flutter/material.dart';

import 'cache.dart';
import 'city.dart';
import 'http_json.dart';

/// Anlık + saatlik + 7 günlük hava durumu. Kaynak: Open-Meteo (anahtarsız).
/// Ağ hatasında örnek veri döner (demo çökmesin), [isSample] = true olur.
class WeatherData {
  WeatherData({
    required this.current,
    required this.hourly,
    required this.daily,
    required this.updatedAt,
    this.isSample = false,
  });

  final CurrentWeather current;
  final List<HourlyWeather> hourly; // önümüzdeki 24 saat
  final List<DailyWeather> daily; // 7 gün
  final DateTime updatedAt;
  final bool isSample;

  /// Asistanın (Gemini function calling) okuyacağı sade JSON.
  Map<String, dynamic> toJson() => {
        'konum': City.name,
        'ornekVeri': isSample,
        'guncelleme': updatedAt.toIso8601String(),
        'anlik': current.toJson(),
        'saatlik': hourly.map((h) => h.toJson()).toList(),
        'gunluk': daily.map((d) => d.toJson()).toList(),
        'uyarilar': iceWarnings(this).map((w) => w.toJson()).toList(),
      };
}

class CurrentWeather {
  CurrentWeather({
    required this.temperature,
    required this.feelsLike,
    required this.humidity,
    required this.precipitation,
    required this.snowfall,
    required this.windSpeed,
    required this.code,
  });

  final double temperature;
  final double feelsLike;
  final int humidity;
  final double precipitation; // mm
  final double snowfall; // cm
  final double windSpeed; // km/sa
  final int code; // WMO hava kodu

  Map<String, dynamic> toJson() => {
        'sicaklik': temperature,
        'hissedilen': feelsLike,
        'nem': humidity,
        'yagisMm': precipitation,
        'karCm': snowfall,
        'ruzgarKmSa': windSpeed,
        'durum': WeatherCode.label(code),
      };
}

class HourlyWeather {
  HourlyWeather({required this.time, required this.temperature, required this.precipProbability, required this.code});

  final DateTime time;
  final double temperature;
  final int precipProbability; // %
  final int code;

  Map<String, dynamic> toJson() => {
        'saat': time.toIso8601String(),
        'sicaklik': temperature,
        'yagisIhtimali': precipProbability,
        'durum': WeatherCode.label(code),
      };
}

class DailyWeather {
  DailyWeather({
    required this.date,
    required this.min,
    required this.max,
    required this.precipSum,
    required this.snowSum,
    required this.precipProbability,
    required this.code,
  });

  final DateTime date;
  final double min;
  final double max;
  final double precipSum;
  final double snowSum;
  final int precipProbability;
  final int code;

  Map<String, dynamic> toJson() => {
        'tarih': date.toIso8601String().substring(0, 10),
        'enDusuk': min,
        'enYuksek': max,
        'yagisMm': precipSum,
        'karCm': snowSum,
        'yagisIhtimali': precipProbability,
        'durum': WeatherCode.label(code),
      };
}

final _cache = TimedCache<WeatherData>(const Duration(minutes: 15));

/// Asistan aracı: `getWeather`. Önbellekli (15 dk).
Future<WeatherData> getWeather({bool forceRefresh = false}) {
  return _cache.get(_fetchWeather, forceRefresh: forceRefresh);
}

Future<WeatherData> _fetchWeather() async {
  final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': '${City.lat}',
    'longitude': '${City.lng}',
    'timezone': City.timezone,
    'forecast_days': '7',
    'current': 'temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,snowfall,weather_code,wind_speed_10m',
    'hourly': 'temperature_2m,precipitation_probability,weather_code',
    'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,snowfall_sum,precipitation_probability_max',
  });

  try {
    final json = await getJson(uri);
    return _parse(json);
  } catch (e) {
    debugPrint('getWeather: ağ hatası, örnek veri kullanılıyor ($e)');
    return sampleWeather();
  }
}

WeatherData _parse(Map<String, dynamic> j) {
  final c = j['current'] as Map<String, dynamic>;
  final h = j['hourly'] as Map<String, dynamic>;
  final d = j['daily'] as Map<String, dynamic>;

  final now = DateTime.now();
  final hourTimes = (h['time'] as List).map((t) => DateTime.parse(t as String)).toList();
  final startIndex = hourTimes.indexWhere((t) => !t.isBefore(DateTime(now.year, now.month, now.day, now.hour)));
  final from = startIndex < 0 ? 0 : startIndex;
  final to = (from + 24).clamp(0, hourTimes.length);

  return WeatherData(
    updatedAt: DateTime.now(),
    current: CurrentWeather(
      temperature: _d(c['temperature_2m']),
      feelsLike: _d(c['apparent_temperature']),
      humidity: _d(c['relative_humidity_2m']).round(),
      precipitation: _d(c['precipitation']),
      snowfall: _d(c['snowfall']),
      windSpeed: _d(c['wind_speed_10m']),
      code: _d(c['weather_code']).round(),
    ),
    hourly: [
      for (var i = from; i < to; i++)
        HourlyWeather(
          time: hourTimes[i],
          temperature: _d((h['temperature_2m'] as List)[i]),
          precipProbability: _d((h['precipitation_probability'] as List)[i]).round(),
          code: _d((h['weather_code'] as List)[i]).round(),
        ),
    ],
    daily: [
      for (var i = 0; i < (d['time'] as List).length; i++)
        DailyWeather(
          date: DateTime.parse((d['time'] as List)[i] as String),
          min: _d((d['temperature_2m_min'] as List)[i]),
          max: _d((d['temperature_2m_max'] as List)[i]),
          precipSum: _d((d['precipitation_sum'] as List)[i]),
          snowSum: _d((d['snowfall_sum'] as List)[i]),
          precipProbability: _d((d['precipitation_probability_max'] as List)[i]).round(),
          code: _d((d['weather_code'] as List)[i]).round(),
        ),
    ],
  );
}

double _d(Object? v) => v is num ? v.toDouble() : 0;

/// Ağ yoksa gösterilecek gerçekçi bir Erzincan kış günü.
WeatherData sampleWeather() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  const temps = [-3.0, -4.0, -5.0, -6.0, -6.0, -5.0, -3.0, -1.0, 1.0, 2.0, 2.0, 1.0];
  return WeatherData(
    isSample: true,
    updatedAt: now,
    current: CurrentWeather(
      temperature: -2, feelsLike: -6, humidity: 88, precipitation: 0.2, snowfall: 0.3, windSpeed: 12, code: 71,
    ),
    hourly: [
      for (var i = 0; i < 24; i++)
        HourlyWeather(
          time: DateTime(now.year, now.month, now.day, now.hour).add(Duration(hours: i)),
          temperature: temps[i % temps.length],
          precipProbability: i < 6 ? 60 : 20,
          code: i < 6 ? 71 : 3,
        ),
    ],
    daily: [
      for (var i = 0; i < 7; i++)
        DailyWeather(
          date: today.add(Duration(days: i)),
          min: -8.0 + i % 3,
          max: 1.0 + i % 4,
          precipSum: i.isEven ? 2.0 : 0,
          snowSum: i.isEven ? 1.5 : 0,
          precipProbability: i.isEven ? 65 : 15,
          code: i.isEven ? 73 : 2,
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Buzlanma / kar uyarısı — kural tabanlı (yapay zekâ değil, açıklanabilir)
// ---------------------------------------------------------------------------

enum WarningLevel { info, warning, danger }

class WeatherWarning {
  WeatherWarning(this.level, this.title, this.message);

  final WarningLevel level;
  final String title;
  final String message;

  Map<String, dynamic> toJson() => {'seviye': level.name, 'baslik': title, 'aciklama': message};
}

/// Kurallar:
/// 1. Şu an ≤ 1°C ve (yağış var ya da nem ≥ %90)       → Buzlanma riski (tehlike)
/// 2. Önümüzdeki 12 saatte ≤ 0°C ve yağış ihtimali ≥ %40 → Buzlanma bekleniyor (dikkat)
/// 3. Şu an kar yağıyor ya da bugün kar ≥ 1 cm          → Kar yağışı (dikkat)
/// 4. Hissedilen ≤ -10°C                                 → Aşırı soğuk (dikkat)
/// 5. Rüzgâr ≥ 50 km/sa                                  → Kuvvetli rüzgâr (dikkat)
List<WeatherWarning> iceWarnings(WeatherData w) {
  final out = <WeatherWarning>[];
  final c = w.current;
  final next12 = w.hourly.take(12);

  if (c.temperature <= 1 && (c.precipitation > 0 || c.humidity >= 90)) {
    out.add(WeatherWarning(
      WarningLevel.danger,
      'Buzlanma riski',
      'Yollar ve kaldırımlar kaygan olabilir. Araç kullanırken hızınızı düşürün, yürürken dikkatli olun.',
    ));
  } else if (next12.any((h) => h.temperature <= 0 && h.precipProbability >= 40)) {
    out.add(WeatherWarning(
      WarningLevel.warning,
      'Buzlanma bekleniyor',
      'Önümüzdeki saatlerde sıcaklık sıfırın altına düşecek ve yağış bekleniyor.',
    ));
  }

  final todaySnow = w.daily.isNotEmpty ? w.daily.first.snowSum : 0;
  if (c.snowfall > 0 || WeatherCode.isSnow(c.code) || todaySnow >= 1) {
    out.add(WeatherWarning(
      WarningLevel.warning,
      'Kar yağışı',
      todaySnow >= 1 ? 'Bugün yaklaşık ${todaySnow.toStringAsFixed(0)} cm kar bekleniyor. Zincir/kış lastiği bulundurun.' : 'Şu anda kar yağıyor. Dağ yollarında dikkatli olun.',
    ));
  }

  if (c.feelsLike <= -10) {
    out.add(WeatherWarning(
      WarningLevel.warning,
      'Aşırı soğuk',
      'Hissedilen sıcaklık ${c.feelsLike.round()}°C. Yaşlılar ve çocuklar için dışarıda uzun süre kalmayın.',
    ));
  }

  if (c.windSpeed >= 50) {
    out.add(WeatherWarning(WarningLevel.warning, 'Kuvvetli rüzgâr', 'Rüzgâr ${c.windSpeed.round()} km/sa. Dışarıdaki eşyaları sabitleyin.'));
  }

  return out;
}

// ---------------------------------------------------------------------------
// WMO hava kodları → Türkçe + simge
// ---------------------------------------------------------------------------

class WeatherCode {
  WeatherCode._();

  static bool isSnow(int code) => const {71, 73, 75, 77, 85, 86}.contains(code);

  static String label(int code) => switch (code) {
        0 => 'Açık',
        1 => 'Az bulutlu',
        2 => 'Parçalı bulutlu',
        3 => 'Kapalı',
        45 || 48 => 'Sisli',
        51 || 53 || 55 => 'Çisenti',
        56 || 57 => 'Donan çisenti',
        61 => 'Hafif yağmur',
        63 => 'Yağmurlu',
        65 => 'Kuvvetli yağmur',
        66 || 67 => 'Donan yağmur',
        71 => 'Hafif kar',
        73 => 'Karlı',
        75 => 'Yoğun kar',
        77 => 'Kar taneleri',
        80 || 81 => 'Sağanak',
        82 => 'Kuvvetli sağanak',
        85 || 86 => 'Kar sağanağı',
        95 => 'Gök gürültülü',
        96 || 99 => 'Dolu ve fırtına',
        _ => 'Bilinmiyor',
      };

  static IconData icon(int code) => switch (code) {
        0 => Icons.wb_sunny_rounded,
        1 || 2 => Icons.wb_cloudy_outlined,
        3 => Icons.cloud_rounded,
        45 || 48 => Icons.foggy,
        51 || 53 || 55 || 61 || 63 || 80 || 81 => Icons.water_drop_rounded,
        65 || 82 => Icons.thunderstorm_outlined,
        56 || 57 || 66 || 67 => Icons.ac_unit_rounded,
        71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit_rounded,
        95 || 96 || 99 => Icons.thunderstorm_rounded,
        _ => Icons.cloud_queue_rounded,
      };
}
