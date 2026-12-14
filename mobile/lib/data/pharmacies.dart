import 'earthquakes.dart' show distanceFromCityKm;

/// Nöbetçi eczaneler.
/// Açık ve anahtarsız bir kaynak olmadığı için liste ÖRNEK VERİDİR (seed).
/// Güncel ve resmî liste için uygulama e-Devlet (TİTCK) sorgulamasına yönlendirir.
class Pharmacy {
  Pharmacy({required this.name, required this.address, required this.lat, required this.lng})
      : distanceKm = distanceFromCityKm(lat, lng);

  final String name;
  final String address;
  final double lat;
  final double lng;
  final double distanceKm; // şehir merkezine uzaklık

  Map<String, dynamic> toJson() => {
        'ad': name,
        'adres': address,
        'konum': {'lat': lat, 'lng': lng},
        'merkezeUzaklikKm': double.parse(distanceKm.toStringAsFixed(1)),
      };
}

class PharmaciesData {
  PharmaciesData({required this.items, required this.updatedAt});

  final List<Pharmacy> items;
  final DateTime updatedAt;
  final bool isSample = true;

  /// Nöbet saatleri (Türkiye'de yaygın düzen).
  static const dutyHours = '18:30 – 08:30';

  /// Resmî güncel liste: e-Devlet, TİTCK nöbetçi eczane sorgulama.
  static const officialUrl = 'https://www.turkiye.gov.tr/saglik-titck-nobetci-eczane-sorgulama';

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'nobetSaatleri': dutyHours,
        'resmiListe': officialUrl,
        'eczaneler': items.map((p) => p.toJson()).toList(),
      };
}

List<Pharmacy> seedPharmacies() => [
      Pharmacy(name: 'Hayat Eczanesi', address: 'Fatih Mah., Hükümet Cad.', lat: 39.7465, lng: 39.4918),
      Pharmacy(name: 'Şifa Eczanesi', address: 'Kızılay Mah., Ordu Cad.', lat: 39.7512, lng: 39.4977),
      Pharmacy(name: 'Merkez Eczanesi', address: 'Hacı Ali Efendi Mah., Fevzipaşa Cad.', lat: 39.7449, lng: 39.4851),
    ];

/// Asistan aracı: `getPharmacies`.
Future<PharmaciesData> getPharmacies({bool forceRefresh = false}) async {
  final items = seedPharmacies()..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  return PharmaciesData(items: items, updatedAt: DateTime.now());
}
