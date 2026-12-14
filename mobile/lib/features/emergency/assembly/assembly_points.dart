import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/location/location_service.dart';
import '../../../core/server/api_client.dart';

/// Acil toplanma alanı.
class AssemblyPoint {
  const AssemblyPoint({
    required this.name,
    required this.lat,
    required this.lng,
    this.neighborhood,
    this.capacity,
    this.distanceKm,
  });

  final String name;
  final String? neighborhood;
  final double lat;
  final double lng;
  final int? capacity;

  /// Kullanıcıya uzaklık; konum bilinmiyorsa null.
  final double? distanceKm;

  /// Yürüyerek yol tarifi (Google Haritalar).
  String get directionsUrl =>
      'https://www.google.com/maps/dir/?api=1&destination='
      '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}&travelmode=walking';

  AssemblyPoint withDistanceFrom(GeoPoint? me) => AssemblyPoint(
    name: name,
    neighborhood: neighborhood,
    lat: lat,
    lng: lng,
    capacity: capacity,
    distanceKm: me == null ? null : distanceKm2(me.lat, me.lng, lat, lng),
  );

  static AssemblyPoint? fromJson(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'];
    final lng = json['lng'];
    final name = json['name'];
    if (lat is! num || lng is! num || name is! String || name.isEmpty) {
      return null;
    }
    final cap = json['capacity'];
    return AssemblyPoint(
      name: name,
      neighborhood: json['neighborhood'] as String?,
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      capacity: cap is num ? cap.toInt() : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'neighborhood': neighborhood,
    'lat': lat,
    'lng': lng,
    'capacity': capacity,
  };
}

/// Nereden geldi: sunucudan (güncel), telefonda saklanan son liste ya da uygulamaya gömülü liste.
enum AssemblySource { server, saved, builtIn }

class AssemblyPointsResult {
  const AssemblyPointsResult({
    required this.points,
    required this.source,
    this.me,
  });

  /// Konum biliniyorsa en yakın önce.
  final List<AssemblyPoint> points;
  final AssemblySource source;
  final GeoPoint? me;

  AssemblyPoint? get nearest => points.isEmpty ? null : points.first;
}

/// Haversine, km.
double distanceKm2(double lat1, double lng1, double lat2, double lng2) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// İnternet yokken de çalışsın diye uygulamaya gömülü liste: sunucudaki
/// `seed.sql` ile aynı. Koordinatlar ÖRNEKTİR, belediye/AFAD listesiyle doğrulanmalı.
const builtInAssemblyPoints = <AssemblyPoint>[
  AssemblyPoint(
    name: 'ÖRNEK Toplanma Alanı 1 (doğrula)',
    neighborhood: 'Merkez',
    lat: 39.7500,
    lng: 39.4900,
    capacity: 2000,
  ),
  AssemblyPoint(
    name: 'ÖRNEK Toplanma Alanı 2 (doğrula)',
    neighborhood: 'Merkez',
    lat: 39.7465,
    lng: 39.5010,
    capacity: 1500,
  ),
  AssemblyPoint(
    name: 'ÖRNEK Toplanma Alanı 3 (doğrula)',
    neighborhood: 'Merkez',
    lat: 39.7550,
    lng: 39.4800,
    capacity: 1000,
  ),
  AssemblyPoint(
    name: 'ÖRNEK Toplanma Alanı 4 (doğrula)',
    neighborhood: 'Merkez',
    lat: 39.7420,
    lng: 39.4850,
    capacity: 1200,
  ),
  AssemblyPoint(
    name: 'ÖRNEK Toplanma Alanı 5 (doğrula)',
    neighborhood: 'Merkez',
    lat: 39.7580,
    lng: 39.5050,
    capacity: 800,
  ),
];

const _kSaved = 'assembly_points_saved';

/// Toplanma alanlarını getirir, hiçbir koşulda hata fırlatmaz:
/// sunucu → telefonda saklanan son liste → gömülü liste. Mesafe telefonda hesaplanır.
Future<AssemblyPointsResult> loadAssemblyPoints({
  ApiClient? api,
  LocationProvider? location,
  Duration locationTimeout = const Duration(seconds: 8),
}) async {
  GeoPoint? me;
  try {
    me = await location?.current(timeout: locationTimeout);
  } catch (_) {}

  List<AssemblyPoint>? points;
  var source = AssemblySource.builtIn;
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {}

  if (api != null) {
    try {
      final json = await api.get(
        '/api/assembly-points?limit=50',
        timeout: const Duration(seconds: 5),
      );
      final list = (json is List ? json : const [])
          .map(AssemblyPoint.fromJson)
          .whereType<AssemblyPoint>()
          .toList();
      if (list.isNotEmpty) {
        points = list;
        source = AssemblySource.server;
        await prefs?.setString(
          _kSaved,
          jsonEncode(list.map((p) => p.toJson()).toList()),
        );
      }
    } catch (_) {}
  }

  if (points == null) {
    try {
      final raw = prefs?.getString(_kSaved);
      if (raw != null) {
        final list = (jsonDecode(raw) as List)
            .map(AssemblyPoint.fromJson)
            .whereType<AssemblyPoint>()
            .toList();
        if (list.isNotEmpty) {
          points = list;
          source = AssemblySource.saved;
        }
      }
    } catch (_) {}
  }

  final withDistance = (points ?? builtInAssemblyPoints)
      .map((p) => p.withDistanceFrom(me))
      .toList();
  if (me != null) {
    withDistance.sort((a, b) => a.distanceKm!.compareTo(b.distanceKm!));
  }
  return AssemblyPointsResult(points: withDistance, source: source, me: me);
}
