import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'cache.dart';
import 'city.dart';
import 'http_json.dart';

/// Son depremler. Kaynak: AFAD Deprem API (anahtarsız).
/// Ağ hatasında örnek veri döner, [EarthquakeData.isSample] = true olur.
class Earthquake {
  Earthquake({
    required this.id,
    required this.place,
    required this.province,
    required this.lat,
    required this.lng,
    required this.depthKm,
    required this.magnitude,
    required this.time,
  }) : distanceKm = distanceFromCityKm(lat, lng);

  final String id;
  final String place; // "Tercan (Erzincan)"
  final String province;
  final double lat;
  final double lng;
  final double depthKm;
  final double magnitude;
  final DateTime time; // yerel saat
  final double distanceKm; // Erzincan merkezine uzaklık

  Map<String, dynamic> toJson() => {
        'yer': place,
        'il': province,
        'buyukluk': magnitude,
        'derinlikKm': depthKm,
        'zaman': time.toIso8601String(),
        'erzincanaUzaklikKm': distanceKm.round(),
        'konum': {'lat': lat, 'lng': lng},
      };
}

class EarthquakeData {
  EarthquakeData({required this.all, required this.updatedAt, this.isSample = false});

  /// Son 7 gün, M ≥ 2, yeniden eskiye.
  final List<Earthquake> all;
  final DateTime updatedAt;
  final bool isSample;

  static const nearRadiusKm = 200.0;

  /// Erzincan'a [nearRadiusKm] km içindekiler.
  List<Earthquake> get near => all.where((e) => e.distanceKm <= nearRadiusKm).toList();

  /// Türkiye genelinde M ≥ 4.
  List<Earthquake> get significant => all.where((e) => e.magnitude >= 4).toList();

  /// Kural: son 24 saatte Erzincan çevresinde M ≥ 4 varsa uyarı göster.
  Earthquake? get recentNearAlert {
    final since = DateTime.now().subtract(const Duration(hours: 24));
    final list = near.where((e) => e.magnitude >= 4 && e.time.isAfter(since)).toList()
      ..sort((a, b) => b.magnitude.compareTo(a.magnitude));
    return list.isEmpty ? null : list.first;
  }

  /// Asistanın okuyacağı sade JSON.
  Map<String, dynamic> toJson() => {
        'kaynak': 'AFAD',
        'ornekVeri': isSample,
        'guncelleme': updatedAt.toIso8601String(),
        'erzincanCevresi200km': near.take(10).map((e) => e.toJson()).toList(),
        'turkiyeM4Ustu': significant.take(10).map((e) => e.toJson()).toList(),
      };
}

final _cache = TimedCache<EarthquakeData>(const Duration(minutes: 5));

/// Asistan aracı: `getEarthquakes`. Önbellekli (5 dk).
Future<EarthquakeData> getEarthquakes({bool forceRefresh = false}) {
  return _cache.get(_fetch, forceRefresh: forceRefresh);
}

Future<EarthquakeData> _fetch() async {
  // AFAD saatleri UTC ister ve UTC döndürür.
  final end = DateTime.now().toUtc();
  final start = end.subtract(const Duration(days: 7));
  final uri = Uri.https('deprem.afad.gov.tr', '/apiv2/event/filter', {
    'start': _afadTime(start),
    'end': _afadTime(end.add(const Duration(hours: 1))),
    'minmag': '2',
    'orderby': 'timedesc',
    'limit': '500',
    'format': 'json',
  });

  try {
    final list = await getJsonList(uri, timeout: const Duration(seconds: 10));
    final quakes = list.map((e) => _parse(e as Map<String, dynamic>)).whereType<Earthquake>().toList()
      ..sort((a, b) => b.time.compareTo(a.time));
    return EarthquakeData(all: quakes, updatedAt: DateTime.now());
  } catch (e) {
    debugPrint('getEarthquakes: ağ hatası, örnek veri kullanılıyor ($e)');
    return sampleEarthquakes();
  }
}

String _afadTime(DateTime utc) => utc.toIso8601String().substring(0, 19);

Earthquake? _parse(Map<String, dynamic> j) {
  final lat = double.tryParse('${j['latitude']}');
  final lng = double.tryParse('${j['longitude']}');
  final mag = double.tryParse('${j['magnitude']}');
  final date = DateTime.tryParse('${j['date']}Z');
  if (lat == null || lng == null || mag == null || date == null) return null;

  final district = (j['district'] as String?)?.trim() ?? '';
  final province = (j['province'] as String?)?.trim() ?? '';
  final place = (district.isNotEmpty && province.isNotEmpty)
      ? '$district ($province)'
      : (j['location'] as String? ?? 'Bilinmeyen yer');

  return Earthquake(
    id: '${j['eventID']}',
    place: place,
    province: province,
    lat: lat,
    lng: lng,
    depthKm: double.tryParse('${j['depth']}') ?? 0,
    magnitude: mag,
    time: date.toLocal(),
  );
}

/// İki nokta arası kuş uçuşu mesafe (haversine), km.
double distanceFromCityKm(double lat, double lng) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat - City.lat);
  final dLng = rad(lng - City.lng);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(City.lat)) * math.cos(rad(lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// İnternet yokken gösterilecek gerçekçi örnek (Erzincan çevresi + Türkiye).
EarthquakeData sampleEarthquakes() {
  final now = DateTime.now();
  Earthquake q(String id, String place, String prov, double lat, double lng, double mag, double depth, int minutesAgo) =>
      Earthquake(
        id: id, place: place, province: prov, lat: lat, lng: lng,
        depthKm: depth, magnitude: mag, time: now.subtract(Duration(minutes: minutesAgo)),
      );
  return EarthquakeData(
    isSample: true,
    updatedAt: now,
    all: [
      q('s1', 'Tercan (Erzincan)', 'Erzincan', 39.78, 40.38, 2.4, 7.1, 38),
      q('s2', 'Kemah (Erzincan)', 'Erzincan', 39.60, 39.03, 2.1, 9.4, 190),
      q('s3', 'Pülümür (Tunceli)', 'Tunceli', 39.49, 39.90, 3.2, 6.8, 420),
      q('s4', 'Sivrice (Elazığ)', 'Elazığ', 38.45, 39.31, 4.1, 11.2, 1300),
      q('s5', 'Refahiye (Erzincan)', 'Erzincan', 39.90, 38.77, 2.6, 5.0, 2600),
      q('s6', 'Akdeniz (Antalya açıkları)', 'Antalya', 36.10, 30.90, 4.3, 24.0, 3100),
    ],
  );
}
