import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Bir konum: enlem, boylam ve (biliniyorsa) metre cinsinden doğruluk.
@immutable
class GeoPoint {
  const GeoPoint(this.lat, this.lng, {this.accuracyM});

  final double lat;
  final double lng;
  final double? accuracyM;

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

/// Konum izninin ve cihaz konum ayarının durumu.
enum LocationStatus {
  /// Henüz sorulmadı / bilinmiyor.
  unknown,

  /// İzin var, konum alınabilir.
  granted,

  /// Kullanıcı izni reddetti (tekrar sorulabilir).
  denied,

  /// "Bir daha sorma" seçildi: yalnızca uygulama ayarlarından açılabilir.
  deniedForever,

  /// Telefonun konum (GPS) ayarı kapalı.
  serviceOff,
}

/// Uygulamanın konuma ulaştığı tek yer. Ekranlar ve kaynaklar yalnızca bu arayüzü bilir;
/// testlerde [NoLocationProvider] ya da sahte bir uygulaması verilir.
abstract interface class LocationProvider {
  /// İzin durumu (ekranlar dinleyip "Konum izni verin" uyarısı gösterebilir).
  ValueListenable<LocationStatus> get status;

  /// İzin yoksa kullanıcıya sorar. Uygulama açılışında bir kez çağrılır.
  Future<LocationStatus> requestPermission();

  /// Güncel konum. İzin yoksa, GPS kapalıysa ya da [timeout] içinde konum alınamazsa `null`.
  /// Konum gerektirmeyen işler (asistan, ihbar) `null` ile de çalışmaya devam eder.
  Future<GeoPoint?> current({Duration timeout});

  /// Telefonun konum ayarları ya da uygulama izin ayarları sayfasını açar.
  Future<void> openSettings();
}

/// Konumsuz çalışma (testler, masaüstü önizleme): her zaman `null` döner.
class NoLocationProvider implements LocationProvider {
  NoLocationProvider();

  @override
  final ValueNotifier<LocationStatus> status = ValueNotifier(
    LocationStatus.unknown,
  );

  @override
  Future<LocationStatus> requestPermission() async => status.value;

  @override
  Future<GeoPoint?> current({Duration timeout = Duration.zero}) async => null;

  @override
  Future<void> openSettings() async {}
}

/// Telefonun GPS'i (geolocator paketi).
///
/// Son alınan konumu [maxAge] boyunca saklar: asistana her soruda GPS beklenmez.
/// Aynı anda gelen istekler tek bir GPS okumasını paylaşır.
class DeviceLocationProvider implements LocationProvider {
  DeviceLocationProvider({this.maxAge = const Duration(minutes: 2)});

  final Duration maxAge;

  @override
  final ValueNotifier<LocationStatus> status = ValueNotifier(
    LocationStatus.unknown,
  );

  GeoPoint? _last;
  DateTime? _lastAt;
  Future<GeoPoint?>? _inFlight;

  @override
  Future<LocationStatus> requestPermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return status.value = LocationStatus.serviceOff;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return status.value = _map(permission);
    } catch (e) {
      debugPrint('Konum izni sorulamadı: $e');
      return status.value;
    }
  }

  @override
  Future<GeoPoint?> current({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final last = _last;
    final at = _lastAt;
    if (last != null && at != null && DateTime.now().difference(at) < maxAge) {
      return last;
    }
    return _inFlight ??= _read(timeout).whenComplete(() => _inFlight = null);
  }

  Future<GeoPoint?> _read(Duration timeout) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        status.value = LocationStatus.serviceOff;
        return _last;
      }
      final permission = await Geolocator.checkPermission();
      status.value = _map(permission);
      if (status.value != LocationStatus.granted) return null;

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: timeout,
          ),
        );
      } on TimeoutException {
        // İç mekânda GPS geç gelebilir: telefonun bildiği son konum yeterli.
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) return _last;
      _last = GeoPoint(pos.latitude, pos.longitude, accuracyM: pos.accuracy);
      _lastAt = DateTime.now();
      return _last;
    } catch (e) {
      debugPrint('Konum alınamadı: $e');
      return _last;
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      if (status.value == LocationStatus.serviceOff) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (e) {
      debugPrint('Ayarlar açılamadı: $e');
    }
  }

  static LocationStatus _map(LocationPermission p) => switch (p) {
    LocationPermission.always ||
    LocationPermission.whileInUse => LocationStatus.granted,
    LocationPermission.deniedForever => LocationStatus.deniedForever,
    LocationPermission.denied => LocationStatus.denied,
    LocationPermission.unableToDetermine => LocationStatus.unknown,
  };
}
