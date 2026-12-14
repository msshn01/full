import 'air_quality.dart';
import 'announcements.dart';
import 'earthquakes.dart';
import 'events.dart';
import 'news.dart';
import 'outages.dart';
import 'pharmacies.dart';
import 'prayer_times.dart';
import 'roads.dart';
import 'transit.dart';
import 'weather.dart';

/// LLM asistanın (Gemini function calling — Temel) kullanacağı şehir araçları.
///
/// Her araç:
///  - parametre almaz, saf bir okuma fonksiyonudur,
///  - JSON'a çevrilebilir bir Map döndürür (Türkçe alan adları),
///  - internet yoksa ÖRNEK VERİ döndürür ve bunu `ornekVeri: true` ile belirtir. Asla hata fırlatmaz.
///
/// Kullanım (asistan tarafında):
///   final decl = geminiFunctionDeclarations();          // istek gövdesindeki "tools" alanı
///   final json = await runCityTool(call.name);           // model bir araç çağırınca
class CityTool {
  const CityTool(this.name, this.description, this.run);

  final String name;
  final String description;
  final Future<Map<String, dynamic>> Function() run;
}

final List<CityTool> cityTools = [
  CityTool(
    'getWeather',
    'Erzincan için anlık hava durumu, önümüzdeki 24 saat ve 7 günlük tahmin; buzlanma, kar, aşırı soğuk ve rüzgâr uyarıları.',
    () async => (await getWeather()).toJson(),
  ),
  CityTool(
    'getAirQuality',
    'Erzincan hava kalitesi indeksi, kategorisi (İyi, Orta, Sağlıksız...), PM2.5/PM10 ve vatandaşa öneri.',
    () async => (await getAirQuality()).toJson(),
  ),
  CityTool(
    'getEarthquakes',
    'Son 7 günün depremleri (AFAD): Erzincan\'a 200 km içindekiler ve Türkiye genelinde 4 ve üzeri olanlar.',
    () async => (await getEarthquakes()).toJson(),
  ),
  CityTool(
    'getOutages',
    'Şu an süren ve planlı elektrik, su ve doğalgaz kesintileri (mahalle, saat, sebep).',
    () async => (await getOutages()).toJson(),
  ),
  CityTool(
    'getPharmacies',
    'Bugünün nöbetçi eczaneleri, nöbet saatleri ve e-Devlet resmî liste bağlantısı.',
    () async => (await getPharmacies()).toJson(),
  ),
  CityTool(
    'getRoads',
    'Sakaltutan ve Kızıldağ geçitleri, Kemah yolu ve Erzincan–Erzurum yolunun durumu; karda zincir uyarısı.',
    () async => (await getRoads()).toJson(),
  ),
  CityTool(
    'getNews',
    'Erzincan ile ilgili son haber başlıkları, kaynakları ve linkleri.',
    () async => (await getNews()).toJson(),
  ),
  CityTool(
    'getEvents',
    'Yaklaşan şehir etkinlikleri (konser, spor, fuar) ve bugün kurulan semt pazarları.',
    () async => (await getEvents()).toJson(),
  ),
  CityTool(
    'getAnnouncements',
    'Belediye ve AFAD\'ın yayınladığı güncel duyurular (bilgi, uyarı, acil).',
    () async => (await getAnnouncements()).toJson(),
  ),
  CityTool(
    'getTransit',
    'Belediye otobüs hatları, güzergâhları, ilk/son sefer ve her hattın sonraki sefer saatleri.',
    () async => (await getTransit()).toJson(),
  ),
  CityTool(
    'getPrayerTimes',
    'Erzincan için bugünün namaz vakitleri (Diyanet yöntemi) ve sıradaki vakit.',
    () async => (await getPrayerTimes()).toJson(),
  ),
];

/// Gemini API `tools` alanı için fonksiyon tanımları.
Map<String, dynamic> geminiFunctionDeclarations() => {
      'functionDeclarations': [
        for (final t in cityTools) {'name': t.name, 'description': t.description},
      ],
    };

/// Modelin çağırdığı aracı çalıştırır. Bilinmeyen araçta ya da beklenmedik hatada
/// bile JSON döner (asistan sohbeti çökmesin).
Future<Map<String, dynamic>> runCityTool(String name) async {
  final tool = cityTools.where((t) => t.name == name).firstOrNull;
  if (tool == null) return {'hata': 'Bilinmeyen araç: $name'};
  try {
    return await tool.run();
  } catch (e) {
    return {'hata': 'Veri alınamadı', 'arac': name};
  }
}
