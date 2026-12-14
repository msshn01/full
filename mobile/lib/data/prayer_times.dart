import 'package:flutter/foundation.dart';

import 'cache.dart';
import 'city.dart';
import 'http_json.dart';

/// Namaz vakitleri. Kaynak: Aladhan API (anahtarsız), Diyanet hesaplama yöntemi (method=13).
class PrayerTime {
  PrayerTime(this.name, this.time);

  final String name; // İmsak, Güneş, Öğle, İkindi, Akşam, Yatsı
  final DateTime time;

  Map<String, dynamic> toJson() => {'vakit': name, 'saat': time.toIso8601String()};
}

class PrayerTimesData {
  PrayerTimesData({required this.times, required this.updatedAt, this.isSample = false});

  final List<PrayerTime> times; // bugünün 6 vakti
  final DateTime updatedAt;
  final bool isSample;

  /// Sıradaki vakit. Yatsı geçtiyse yarının imsakı (yaklaşık: bugünkü + 1 gün).
  PrayerTime next(DateTime now) {
    for (final t in times) {
      if (t.time.isAfter(now)) return t;
    }
    final first = times.first;
    return PrayerTime(first.name, first.time.add(const Duration(days: 1)));
  }

  Map<String, dynamic> toJson() => {
        'konum': City.name,
        'yontem': 'Diyanet',
        'ornekVeri': isSample,
        'vakitler': times.map((t) => t.toJson()).toList(),
        'siradaki': next(DateTime.now()).toJson(),
      };
}

/// Aladhan alan adı → Türkçe vakit adı (Diyanet'te "İmsak" = Fajr).
const _names = {
  'Fajr': 'İmsak',
  'Sunrise': 'Güneş',
  'Dhuhr': 'Öğle',
  'Asr': 'İkindi',
  'Maghrib': 'Akşam',
  'Isha': 'Yatsı',
};

final _cache = TimedCache<PrayerTimesData>(const Duration(hours: 6));

/// Asistan aracı: `getPrayerTimes`.
Future<PrayerTimesData> getPrayerTimes({bool forceRefresh = false}) {
  // Gün değiştiyse önbelleği yenile.
  return _cache.get(_fetch, forceRefresh: forceRefresh || _cachedDay != _today());
}

int? _cachedDay;
int _today() {
  final n = DateTime.now();
  return n.year * 10000 + n.month * 100 + n.day;
}

Future<PrayerTimesData> _fetch() async {
  final now = DateTime.now();
  final date = '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}';
  final uri = Uri.https('api.aladhan.com', '/v1/timings/$date', {
    'latitude': '${City.lat}',
    'longitude': '${City.lng}',
    'method': '13',
    'timezonestring': City.timezone,
  });
  try {
    final j = await getJson(uri);
    final t = (j['data'] as Map<String, dynamic>)['timings'] as Map<String, dynamic>;
    final times = [
      for (final e in _names.entries) PrayerTime(e.value, _at(now, '${t[e.key]}')),
    ];
    _cachedDay = _today();
    return PrayerTimesData(times: times, updatedAt: now);
  } catch (e) {
    debugPrint('getPrayerTimes: ağ hatası, örnek veri kullanılıyor ($e)');
    return samplePrayerTimes();
  }
}

/// "12:22" ya da "12:22 (+03)" → bugünün o saati.
DateTime _at(DateTime day, String hhmm) {
  final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(hhmm)!;
  return DateTime(day.year, day.month, day.day, int.parse(m.group(1)!), int.parse(m.group(2)!));
}

/// Aralık ortası Erzincan için yaklaşık vakitler.
PrayerTimesData samplePrayerTimes() {
  final now = DateTime.now();
  const raw = {'İmsak': '05:58', 'Güneş': '07:28', 'Öğle': '12:22', 'İkindi': '14:45', 'Akşam': '17:05', 'Yatsı': '18:30'};
  return PrayerTimesData(
    isSample: true,
    updatedAt: now,
    times: [for (final e in raw.entries) PrayerTime(e.key, _at(now, e.value))],
  );
}
