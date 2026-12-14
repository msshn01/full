import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'mesh_protocol.dart';

/// Ağdaki kişi kimliği: 4 rastgele bayt, 8 büyük harf hex. Telefon numarası ya da TC KULLANILMAZ.
String newPersonId([Random? random]) {
  final r = random ?? Random.secure();
  while (true) {
    final id = List.generate(
      4,
      (_) => r.nextInt(256),
    ).map((b) => b.toRadixString(16).padLeft(2, '0')).join().toUpperCase();
    if (id != '00000000') return id;
  }
}

bool isPersonId(String s) =>
    RegExp(r'^[0-9A-F]{8}$').hasMatch(s) && s != '00000000';

/// TC numarası telefondan çıkmaz: ağda SHA-256'dan türetilen 6 haneli kod gezer.
String tcCode(String tc11) {
  final h = sha256.convert(ascii.encode(tc11)).bytes;
  final v = ((h[0] << 24) | (h[1] << 16) | (h[2] << 8) | h[3]) & 0xFFFFFFFF;
  return (v % 1000000).toString().padLeft(6, '0');
}

/// TC kimlik numarası algoritması (11 hane, ilk hane 0 değil, 10. ve 11. hane kontrol).
bool isValidTc(String tc) {
  if (!RegExp(r'^[1-9][0-9]{10}$').hasMatch(tc)) return false;
  final d = tc.split('').map(int.parse).toList();
  final odd = d[0] + d[2] + d[4] + d[6] + d[8];
  final even = d[1] + d[3] + d[5] + d[7];
  if (((odd * 7) - even) % 10 != d[9]) return false;
  return d.take(10).reduce((a, b) => a + b) % 10 == d[10];
}

/// SOS kapatma sırrı: 8 rastgele bayt. SOS'ta özeti, "Kurtarıldım" derken kendisi gider.
List<int> newCloseSecret([Random? random]) {
  final r = random ?? Random.secure();
  return List.generate(8, (_) => r.nextInt(256));
}

String bytesToHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join().toUpperCase();

/// Hex metni baytlara çevirir. Bozuk çiftler 0 sayılır (hata fırlatmaz).
List<int> hexToBytes(String hex) => [
  for (var i = 0; i + 1 < hex.length; i += 2)
    int.tryParse(hex.substring(i, i + 2), radix: 16) ?? 0,
];

/// Kart kimliği: 12 büyük harf hex (MAC).
bool isCardId(String s) => RegExp(r'^[0-9A-F]{12}$').hasMatch(s);

/// Kart ipucunu doğrular: geçersizse null (komutta `-` gider, mesaj yine ulaşır).
String? cleanCardHint(String? s) {
  if (s == null) return null;
  final up = s.trim().toUpperCase();
  return isCardId(up) ? up : null;
}

/// Konum ipucunu doğrular ve kartın beklediği biçime getirir (5 ondalık). Geçersizse null.
String? cleanLocationHint(String? s) {
  if (s == null) return null;
  final g = parseGeo(s.trim());
  if (g == null || g.lat.abs() > 90 || g.lng.abs() > 180) return null;
  return formatGeo(g.lat, g.lng);
}

/// Kapatma sırrının özeti: SHA-256'nın ilk 4 baytı → 8 hex hane.
String closeDigest(List<int> secret8) =>
    bytesToHex(sha256.convert(secret8).bytes.sublist(0, 4));

/// Kişi kodu QR'ı: `acilmesh:1:<KISI>:<KART|->:<KONUM|->:<ad>`.
String contactQr(String person, String? card, String? location, String name) =>
    'acilmesh:1:$person:${card ?? '-'}:${location ?? '-'}:$name';

/// QR'dan kişi. Biçim bozuksa null.
({String person, String? card, String? location, String name})? parseContactQr(
  String raw,
) {
  final s = raw.trim();
  if (!s.startsWith('acilmesh:1:')) {
    // Elle girilen 8 haneli kimlik de kabul.
    final id = s.toUpperCase();
    return isPersonId(id)
        ? (person: id, card: null, location: null, name: '-')
        : null;
  }
  final parts = s.split(':');
  if (parts.length < 6) return null;
  final person = parts[2].toUpperCase();
  if (!isPersonId(person)) return null;
  // Bozuk ipucu kişiyi eklemeye engel değil, ama karta gönderilirse her SEND
  // "ERR ipucu karti" / "ERR konum bicimi" ile reddedilir. Bu yüzden `-` sayılır.
  final name = parts.sublist(5).join(':').trim();
  return (
    person: person,
    card: cleanCardHint(parts[3]),
    location: cleanLocationHint(parts[4]),
    name: name.isEmpty ? '-' : name,
  );
}
