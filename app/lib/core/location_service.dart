import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Basit enlem/boylam çifti.
class LatLng2 {
  const LatLng2(this.lat, this.lng);

  final double lat;
  final double lng;
}

/// Kullanıcının konumu (ORTAK: asistan, ihbar, acil durum kullanır).
///
/// - İlk çağrıda izin ister. İzin yoksa / konum kapalıysa / zaman aşımında `null` döner, uygulama çökmez.
/// - Son başarılı konum önbellekte tutulur; [maxAge] içindeyse tekrar GPS'e gidilmez.
///
/// Kullanım:  `final loc = await LocationService.current();  if (loc != null) { loc.lat, loc.lng }`
class LocationService {
  LocationService._();

  static LatLng2? _last;
  static DateTime? _lastAt;

  static Future<LatLng2?> current({
    Duration timeout = const Duration(seconds: 5),
    Duration maxAge = const Duration(minutes: 2),
  }) async {
    if (_last != null && _lastAt != null && DateTime.now().difference(_lastAt!) < maxAge) {
      return _last;
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return _last;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return _last;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeout),
      );
      _last = LatLng2(position.latitude, position.longitude);
      _lastAt = DateTime.now();
      return _last;
    } catch (e) {
      debugPrint('LocationService: $e');
      return _last;
    }
  }
}
