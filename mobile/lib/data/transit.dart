/// Otobüs durağı (gerçek Erzincan koordinatları).
class BusStop {
  const BusStop({
    required this.name,
    required this.lat,
    required this.lng,
    this.landmark,
  });

  final String name;
  final double lat;
  final double lng;
  final String? landmark;

  Map<String, dynamic> toJson() => {
        'ad': name,
        'lat': lat,
        'lng': lng,
        if (landmark != null) 'yakini': landmark,
      };
}

/// Hat üzerinde tarifeye göre tahmini otobüs konumu (örnek canlı gösterim).
class EstimatedBusPosition {
  const EstimatedBusPosition({
    required this.lat,
    required this.lng,
    required this.nextStop,
    required this.headingToEnd,
  });

  final double lat;
  final double lng;
  final BusStop nextStop;
  final bool headingToEnd;
}

/// Belediye otobüs hatları, durakları ve sonraki sefer saatleri.
/// Açık bir toplu taşıma API'si olmadığı için hatlar ÖRNEK VERİDİR (seed);
/// sonraki seferler, ilk/son sefer ve sefer aralığından hesaplanır.
class BusLine {
  const BusLine({
    required this.code,
    required this.name,
    required this.route,
    required this.first,
    required this.last,
    required this.everyMinutes,
    this.colorValue = 0xFF0E5A8A,
    this.stops = const [],
  });

  final String code;
  final String name;
  final String route;
  final Duration first; // gün başından itibaren (06:30 → 6s 30dk)
  final Duration last;
  final int everyMinutes;
  final int colorValue;
  final List<BusStop> stops;

  /// [now] sonrasındaki en fazla [count] sefer. Bugünkü seferler bittiyse boş liste.
  List<DateTime> nextDepartures(DateTime now, {int count = 2}) {
    final day = DateTime(now.year, now.month, now.day);
    final out = <DateTime>[];
    for (var t = day.add(first); !t.isAfter(day.add(last)); t = t.add(Duration(minutes: everyMinutes))) {
      if (!t.isBefore(now)) out.add(t);
      if (out.length == count) break;
    }
    return out;
  }

  /// Sefer saatleri içindeyken hat üzerinde yumuşak ilerleyen tahmini otobüs konumu.
  EstimatedBusPosition? estimatedPosition(DateTime now) {
    if (stops.length < 2) return null;
    final day = DateTime(now.year, now.month, now.day);
    final start = day.add(first);
    final end = day.add(last);
    if (now.isBefore(start) || now.isAfter(end)) return null;

    // Her hat kendi sefer aralığına göre gidiş-dönüş döngüsü yapar.
    final cycleSeconds = (everyMinutes * 60).clamp(600, 3600);
    final elapsed = now.difference(start).inSeconds + (code.hashCode.abs() % 240);
    final phase = (elapsed % (cycleSeconds * 2)) / cycleSeconds; // 0..2
    final forward = phase <= 1.0;
    final t = forward ? phase : (2.0 - phase); // 0..1

    final segments = stops.length - 1;
    final scaled = (t * segments).clamp(0.0, segments.toDouble());
    final idx = scaled.floor().clamp(0, segments - 1);
    final localT = scaled - idx;

    final a = stops[idx];
    final b = stops[idx + 1];
    final lat = a.lat + (b.lat - a.lat) * localT;
    final lng = a.lng + (b.lng - a.lng) * localT;
    final nextStop = forward ? b : a;

    return EstimatedBusPosition(
      lat: lat,
      lng: lng,
      nextStop: nextStop,
      headingToEnd: forward,
    );
  }

  Map<String, dynamic> toJson(DateTime now) => {
        'hat': code,
        'ad': name,
        'guzergah': route,
        'ilkSefer': _hhmm(first),
        'sonSefer': _hhmm(last),
        'aralikDk': everyMinutes,
        'sonrakiSeferler': nextDepartures(now).map((t) => t.toIso8601String()).toList(),
        if (stops.isNotEmpty) 'duraklar': stops.map((s) => s.toJson()).toList(),
      };
}

String _hhmm(Duration d) =>
    '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}';

String formatClock(Duration d) => _hhmm(d);

class TransitData {
  TransitData({required this.lines, required this.updatedAt});

  final List<BusLine> lines;
  final DateTime updatedAt;
  final bool isSample = true;

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'hatlar': lines.map((l) => l.toJson(DateTime.now())).toList(),
      };
}

const seedBusLines = [
  BusLine(
    code: '1',
    name: 'Üniversite – Merkez',
    route: 'Yalnızbağ Kampüsü, Hastane, Dörtyol, Merkez',
    first: Duration(hours: 6, minutes: 30),
    last: Duration(hours: 23),
    everyMinutes: 15,
    colorValue: 0xFF0E5A8A,
    stops: [
      BusStop(name: 'EBYÜ Yalnızbağ Kampüsü', lat: 39.7765, lng: 39.3945, landmark: 'Üniversite ana kapı'),
      BusStop(name: 'Mengücek Gazi Hastanesi', lat: 39.7448, lng: 39.4765, landmark: 'Eğitim ve Araştırma Hastanesi'),
      BusStop(name: 'Dörtyol Meydanı', lat: 39.7495, lng: 39.4912, landmark: 'Cumhuriyet Caddesi'),
      BusStop(name: 'Hükümet Konağı', lat: 39.7514, lng: 39.4962, landmark: 'Valilik önü'),
      BusStop(name: 'Merkez · Saat Kulesi', lat: 39.7524, lng: 39.4926, landmark: 'Şehir merkezi'),
    ],
  ),
  BusLine(
    code: '3',
    name: 'Otogar – Merkez',
    route: 'Otogar, Ergenekon, Kızılay, Merkez',
    first: Duration(hours: 6),
    last: Duration(hours: 22, minutes: 30),
    everyMinutes: 20,
    colorValue: 0xFFC86A28,
    stops: [
      BusStop(name: 'Erzincan Otogarı', lat: 39.7392, lng: 39.5155, landmark: 'Şehirlerarası terminal'),
      BusStop(name: 'Ergenekon Mahallesi', lat: 39.7445, lng: 39.5060, landmark: 'Ergenekon Bulvarı'),
      BusStop(name: 'Kızılay Meydanı', lat: 39.7478, lng: 39.4982, landmark: 'Kızılay Parkı yanı'),
      BusStop(name: 'Merkez · Cumhuriyet', lat: 39.7518, lng: 39.4932, landmark: 'Ordu Caddesi'),
    ],
  ),
  BusLine(
    code: '7',
    name: 'Fatih – Sanayi',
    route: 'Fatih, Yunus Emre, Merkez, Akyazı, Sanayi',
    first: Duration(hours: 7),
    last: Duration(hours: 21),
    everyMinutes: 30,
    colorValue: 0xFF0F766E,
    stops: [
      BusStop(name: 'Fatih Mahallesi', lat: 39.7582, lng: 39.4775, landmark: 'Fatih Sağlık Ocağı'),
      BusStop(name: 'Yunus Emre', lat: 39.7555, lng: 39.4855, landmark: 'Yunus Emre Parkı'),
      BusStop(name: 'Merkez · Dörtyol', lat: 39.7502, lng: 39.4920, landmark: 'Halitpaşa Caddesi'),
      BusStop(name: 'Akyazı Kavşağı', lat: 39.7458, lng: 39.5110, landmark: 'Erzurum yolu üzeri'),
      BusStop(name: 'Sanayi Sitesi', lat: 39.7405, lng: 39.5275, landmark: 'Küçük Sanayi girişi'),
    ],
  ),
  BusLine(
    code: '2',
    name: 'Havalimanı – Merkez',
    route: 'Havalimanı, Akyazı, Kızılay, Merkez',
    first: Duration(hours: 6, minutes: 45),
    last: Duration(hours: 22, minutes: 45),
    everyMinutes: 30,
    colorValue: 0xFF6D28D9,
    stops: [
      BusStop(name: 'Yıldırım Akbulut Havalimanı', lat: 39.7102, lng: 39.5270, landmark: 'Terminal kapısı'),
      BusStop(name: 'Akyazı', lat: 39.7365, lng: 39.5168, landmark: 'Havalimanı yolu'),
      BusStop(name: 'Kızılay Meydanı', lat: 39.7475, lng: 39.4988, landmark: 'Kızılay kavşağı'),
      BusStop(name: 'Merkez · Saat Kulesi', lat: 39.7521, lng: 39.4930, landmark: 'Şehir merkezi'),
    ],
  ),
];

/// Asistan aracı: `getTransit`.
Future<TransitData> getTransit({bool forceRefresh = false}) async =>
    TransitData(lines: seedBusLines, updatedAt: DateTime.now());
