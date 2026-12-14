import 'weather.dart';

/// Yol ve geçit durumu.
/// Karayolları'nın (KGM) açık bir API'si olmadığı için temel durum ÖRNEK VERİDİR.
/// Üzerine kural tabanlı akıllı katman eklenir: hava durumunda kar/buzlanma varsa
/// yüksek geçitler otomatik olarak "Dikkat" durumuna çekilir.
enum RoadStatus { open, caution, closed }

extension RoadStatusLabel on RoadStatus {
  String get label => switch (this) {
        RoadStatus.open => 'Açık',
        RoadStatus.caution => 'Dikkat',
        RoadStatus.closed => 'Kapalı',
      };
}

class Road {
  Road({
    required this.name,
    required this.route,
    required this.status,
    required this.note,
    this.isPass = false,
    this.weatherAdjusted = false,
  });

  final String name;
  final String route;
  final RoadStatus status;
  final String note;
  final bool isPass; // yüksek rakımlı geçit mi
  final bool weatherAdjusted; // durum hava kuralıyla mı değişti

  Road copyWith({RoadStatus? status, String? note, bool? weatherAdjusted}) => Road(
        name: name,
        route: route,
        isPass: isPass,
        status: status ?? this.status,
        note: note ?? this.note,
        weatherAdjusted: weatherAdjusted ?? this.weatherAdjusted,
      );

  Map<String, dynamic> toJson() => {
        'ad': name,
        'guzergah': route,
        'durum': status.label,
        'aciklama': note,
        'gecit': isPass,
        'havaKuraliylaGuncellendi': weatherAdjusted,
      };
}

class RoadsData {
  RoadsData({required this.roads, required this.updatedAt});

  final List<Road> roads;
  final DateTime updatedAt;
  final bool isSample = true; // temel durum örnek veri

  static const hotline = '159'; // Alo 159 Karayolları

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'not': 'Temel durum örnek veridir; kar/buzlanma kuralı hava durumundan otomatik uygulanır.',
        'karayollariHatti': hotline,
        'yollar': roads.map((r) => r.toJson()).toList(),
      };
}

/// Örnek temel durum (seed).
List<Road> seedRoads() => [
      Road(
        name: 'Sakaltutan Geçidi',
        route: 'Erzincan – Gümüşhane (Kelkit)',
        status: RoadStatus.open,
        note: 'Yol açık. Kış lastiği önerilir.',
        isPass: true,
      ),
      Road(
        name: 'Kızıldağ Geçidi',
        route: 'Erzincan – Refahiye – Sivas',
        status: RoadStatus.open,
        note: 'Yol açık.',
        isPass: true,
      ),
      Road(
        name: 'Kemah yolu',
        route: 'Erzincan – Kemah',
        status: RoadStatus.open,
        note: 'Yol açık.',
      ),
      Road(
        name: 'Erzincan – Erzurum (D100)',
        route: 'Erzincan – Tercan – Erzurum',
        status: RoadStatus.open,
        note: 'Yol açık.',
      ),
    ];

/// Kural: bugün kar ≥ 1 cm, ya da (en düşük ≤ -2°C ve yağış ihtimali ≥ %40)
/// → geçitler "Dikkat: zincir/kış lastiği"; diğer yollar "Dikkat: buzlanma" (zaten kapalıysa dokunma).
List<Road> applyWeatherRule(List<Road> roads, WeatherData? weather) {
  if (weather == null || weather.daily.isEmpty) return roads;
  final today = weather.daily.first;
  final snowy = today.snowSum >= 1 || WeatherCode.isSnow(weather.current.code);
  final icy = today.min <= -2 && today.precipProbability >= 40;
  if (!snowy && !icy) return roads;

  return [
    for (final r in roads)
      if (r.status == RoadStatus.closed)
        r
      else if (r.isPass)
        r.copyWith(
          status: RoadStatus.caution,
          note: snowy ? 'Kar yağışı var. Zincir ve kış lastiği olmadan geçmeyin.' : 'Buzlanma riski. Zincir bulundurun.',
          weatherAdjusted: true,
        )
      else
        r.copyWith(
          status: RoadStatus.caution,
          note: 'Yer yer buzlanma olabilir. Hızınızı düşürün.',
          weatherAdjusted: true,
        ),
  ];
}

/// Asistan aracı: `getRoads`. Hava durumu önbellekten gelir (ek istek atmaz).
Future<RoadsData> getRoads({bool forceRefresh = false}) async {
  WeatherData? w;
  try {
    w = await getWeather(forceRefresh: forceRefresh);
  } catch (_) {
    w = null;
  }
  return RoadsData(roads: applyWeatherRule(seedRoads(), w), updatedAt: DateTime.now());
}
