import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../app/theme.dart';

/// İnternetsiz acil durum ağı (LoRa kartları) ile telefonun ortak sabitleri.
/// Kaynak: `mesh/firmware/main/protocol.h` (§8 durumlar, §9 kodlar, §11 yayın, §12 komutlar).
/// Çelişki olursa protocol.h doğrudur.
class MeshUuids {
  static const service = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const rx = '6e400002-b5a3-f393-e0a9-e50e24dcca9e'; // telefon yazar
  static const tx =
      '6e400003-b5a3-f393-e0a9-e50e24dcca9e'; // telefon bildirim alır
}

/// Kart reklamındaki üretici verisi: şirket 0xFFFF, baytlar `'A' 'M' 01 <rol> <mod> <kart 6 bayt>`.
const meshManufacturerId = 0xFFFF;

/// Bir satır en fazla 256 bayt; sohbet metni ve SOS notu en fazla 48 bayt.
const meshTextMaxBytes = 48;
const meshNameMaxBytes = 12;

enum CardRole {
  bina('BINA', 'Bina kartı'),
  kurtarici('KURTARICI', 'Kurtarma ekibi'),
  toplanma('TOPLANMA', 'Toplanma alanı'),
  merkez('MERKEZ', 'AFAD merkezi');

  const CardRole(this.code, this.label);
  final String code;
  final String label;

  static CardRole? fromCode(String s) {
    for (final r in values) {
      if (r.code == s) return r;
    }
    return null;
  }

  static CardRole? fromByte(int b) =>
      b >= 0 && b < values.length ? values[b] : null;
}

/// §8 durumlar. Sıra protocol.h'deki sayılarla aynı.
enum MeshStatus {
  bilinmiyor('BILINMIYOR', 'Bilgi yok', Colors.grey, 1),
  cevapsiz('CEVAPSIZ', 'Cevap vermedi', AppColors.warning, 1),
  yardim('YARDIM', 'Yardım istiyor', AppColors.danger, 0),
  olasiMahsur('OLASI_MAHSUR', 'Muhtemelen mahsur', AppColors.danger, 0),
  ekipYolda('EKIP_YOLDA', 'Ekip yolda', AppColors.copper, 0),
  guvende('GUVENDE', 'Güvende', AppColors.success, 2),
  izleniyor('IZLENIYOR', 'Tekrar riskli yerde', AppColors.warning, 0);

  const MeshStatus(this.code, this.label, this.color, this.group);
  final String code;
  final String label;
  final Color color;

  /// Kurtarıcı listesindeki grup: 0 tehlikede, 1 bilinmiyor, 2 güvende.
  final int group;

  bool get active => group == 0;

  static MeshStatus fromCode(String s) {
    for (final v in values) {
      if (v.code == s) return v;
    }
    return bilinmiyor;
  }
}

/// Durumu kim değiştirdi (`KIM`).
String changedByLabel(int by) => switch (by) {
  1 => 'kendisi',
  2 => 'kurtarma ekibi',
  3 => 'yetkili',
  4 => 'toplanma alanı',
  5 => 'kart',
  _ => 'ağ',
};

/// §9 hazır mesaj kodları. İlk ikisi sohbet ekranında en üstte.
const quickMessages = <int, String>{
  1: 'İyiyim',
  2: 'Toplanma alanındayım',
  3: 'Enkaz altındayım',
  4: 'Yaralıyım',
  5: 'Mahsur kaldım (bina ayakta, çıkamıyorum)',
  6: 'Yanımda yaralı var',
  10: 'Su lazım',
  11: 'İlaç lazım',
  12: 'Barınma / battaniye lazım',
  13: 'Gıda lazım',
  14: 'Bebek maması / bez lazım',
  20: 'Gaz kokusu var',
  21: 'Yangın var',
  22: 'Bina çökmek üzere',
  30: 'Engelli / yatalak birey var',
  31: 'Çocuk yalnız',
  32: 'Yaşlı yalnız',
};

/// §9 ihtiyaç maskesi: bit sırası protocol.h ile aynı.
class MeshNeed {
  const MeshNeed(this.bit, this.label, this.icon);
  final int bit;
  final String label;
  final IconData icon;
  int get mask => 1 << bit;
}

const meshNeeds = <MeshNeed>[
  MeshNeed(0, 'Enkaz altındayım', Icons.domain_disabled_rounded),
  MeshNeed(1, 'Yaralıyım', Icons.personal_injury_rounded),
  MeshNeed(2, 'Mahsur kaldım', Icons.door_front_door_rounded),
  MeshNeed(3, 'Yanımda yaralı var', Icons.healing_rounded),
  MeshNeed(4, 'Su', Icons.water_drop_rounded),
  MeshNeed(5, 'İlaç', Icons.medication_rounded),
  MeshNeed(6, 'Barınma / battaniye', Icons.night_shelter_rounded),
  MeshNeed(7, 'Gıda', Icons.restaurant_rounded),
  MeshNeed(8, 'Bebek maması / bez', Icons.child_friendly_rounded),
  MeshNeed(9, 'Gaz kokusu var', Icons.gas_meter_rounded),
  MeshNeed(10, 'Yangın var', Icons.local_fire_department_rounded),
  MeshNeed(11, 'Bina çökmek üzere', Icons.warning_rounded),
  MeshNeed(12, 'Engelli / yatalak birey', Icons.accessible_rounded),
  MeshNeed(13, 'Çocuk yalnız', Icons.child_care_rounded),
  MeshNeed(14, 'Yaşlı yalnız', Icons.elderly_rounded),
];

/// Kartın ihtiyaç adları (firmware `NEED_NAMES`, bit sırasıyla). Sunucuya giden
/// `needs[]` bunlarla yazılır; sunucu panel kategorilerine (SU_GIDA, ENKAZ…) çevirir.
const meshNeedCodes = <String>[
  'ENKAZ',
  'YARALI',
  'MAHSUR',
  'YANIMDA_YARALI',
  'SU',
  'ILAC',
  'BARINMA',
  'GIDA',
  'BEBEK',
  'GAZ',
  'YANGIN',
  'COKME',
  'ENGELLI',
  'COCUK',
  'YASLI',
];

List<String> needCodesFromMask(int mask) => [
  for (var bit = 0; bit < meshNeedCodes.length; bit++)
    if (mask & (1 << bit) != 0) meshNeedCodes[bit],
];

List<MeshNeed> needsFromMask(int mask) => [
  for (final n in meshNeeds)
    if (mask & n.mask != 0) n,
];

/// §14 kartın hata satırları → kullanıcıya gösterilecek Türkçe metin.
/// null: kullanıcıya gösterilmez (uygulama kendisi halleder).
String? translateCardError(String err) {
  final e = err.trim();
  if (e.startsWith('once HELLO')) return null;
  if (e.startsWith('bos mesaj')) return 'Mesaj boş olamaz.';
  final hak = RegExp(r'mesaj hakkin doldu, (\d+) sn').firstMatch(e);
  if (hak != null) {
    return 'Mesaj hakkın doldu. ${hak.group(1)} sn sonra yeni hak. Hazır mesajlar serbest.';
  }
  if (e.startsWith('kanal cok yogun')) {
    return 'Ağ çok yoğun, sadece hazır mesaj gönderebilirsin.';
  }
  if (e.startsWith('kayit bellegi dolu')) {
    return 'Kart dolu, başka bir karta bağlan.';
  }
  if (e.startsWith('kapatma sirri')) {
    return 'Kapatma bilgisi bulunamadı. Toplanma alanındaki görevliye ya da kurtarıcıya bildir; '
        'toplanma alanı kartına bağlanmak da seni güvende işaretler.';
  }
  if (e.startsWith('bu kartta boyle bir kayit yok')) {
    return 'Bu kişi bu kartta kayıtlı değil.';
  }
  if (e.startsWith('kisi zaten guvende')) return 'Kişi zaten güvende.';
  if (e.startsWith('yetkili girisi gerekli')) {
    return 'Bu işlem için yetkili girişi gerekli.';
  }
  final kalan = RegExp(r'PIN yanlis \((\d+) deneme kaldi\)').firstMatch(e);
  if (kalan != null) {
    return 'PIN yanlış. ${kalan.group(1)} deneme hakkın kaldı.';
  }
  final kilit = RegExp(r'PIN yanlis, kart (\d+) sn kilitlendi').firstMatch(e);
  if (kilit != null) {
    return 'PIN yanlış. Kart ${kilit.group(1)} saniye kilitlendi.';
  }
  final bekle = RegExp(r'cok fazla yanlis deneme, (\d+) sn').firstMatch(e);
  if (bekle != null) {
    return 'Çok fazla yanlış deneme. ${bekle.group(1)} sn bekle.';
  }
  if (e.startsWith('satir cok uzun')) return null;
  return 'İşlem yapılamadı.';
}

/// Konum biçimi: 5 ondalık, virgül, boşluksuz. Bilinmiyorsa `-`.
String formatGeo(double? lat, double? lng) => lat == null || lng == null
    ? '-'
    : '${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}';

/// `39.74713,39.49048` → (lat, lng). `-` ya da bozuksa null.
({double lat, double lng})? parseGeo(String s) {
  if (s == '-' || s.isEmpty) return null;
  final parts = s.split(',');
  if (parts.length != 2) return null;
  final lat = double.tryParse(parts[0]);
  final lng = double.tryParse(parts[1]);
  if (lat == null || lng == null) return null;
  if (lat == 0 && lng == 0) return null;
  return (lat: lat, lng: lng);
}

/// UTF-8'de en fazla [maxBytes] bayt: karakter sınırında keser, yarım harf bırakmaz.
String truncateUtf8(String s, int maxBytes) {
  if (utf8.encode(s).length <= maxBytes) return s;
  final out = StringBuffer();
  var used = 0;
  for (final rune in s.runes) {
    final ch = String.fromCharCode(rune);
    final n = utf8.encode(ch).length;
    if (used + n > maxBytes) break;
    out.write(ch);
    used += n;
  }
  return out.toString();
}

int utf8Length(String s) => utf8.encode(s).length;

/// Ağdaki ad: boşluk yerine `_`, `|` yok, en fazla 12 bayt.
String meshName(String raw) {
  final cleaned = raw
      .trim()
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll('|', '');
  final cut = truncateUtf8(cleaned, meshNameMaxBytes);
  return cut.isEmpty ? 'Kullanici' : cut;
}

/// Ağdan gelen adı ekranda göstermek için: `_` → boşluk.
String displayName(String meshName) =>
    meshName == '-' ? 'İsimsiz' : meshName.replaceAll('_', ' ');
