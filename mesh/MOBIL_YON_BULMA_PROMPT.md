# Görev: Kurtarıcı için "Yön bul" ekranı (GPS + pusula, internetsiz)

Bu belge, `mesh/MOBIL_ENTEGRASYON_PROMPT.md`'nin **devamıdır**. Önce o belgeyi oku. Burada o belgedeki
BLE katmanının (§4) ve kurtarıcı listesinin (§8) var olduğu varsayılıyor. Henüz yoksa bu ekranı
**sahte kartla** (§4.5) ve aşağıdaki test hedefiyle geliştir; gerçek bağlantı gelince kendiliğinden çalışır.

**Kart yazılımında (C) hiçbir değişiklik gerekmiyor.** Gereken her veri kartın bugün gönderdiği
`REC` satırında var. Kart koduna dokunma.

---

## 0. Kurallar (ana belgeyle aynı)

- **14 Aralık 2026 22:00'den sonra commit/push yok.** Son push en geç 21:30.
- Kodun tamamı `mobile/lib/features/emergency/rescuer/` altında. Başka ekibin klasörlerine dokunma.
- `mobile/pubspec.yaml` ortak dosya: paket eklemeden önce ekibe haber ver.
- Arayüz metinleri Türkçe, kod (sınıf/değişken/fonksiyon) İngilizce.
- Demo hiçbir koşulda çökmemeli: sensör yoksa, konum yoksa, kart bağlantısı koptuysa ekran
  anlamlı bir mesaj gösterir, istisna fırlatmaz.

---

## 1. Ne yapıyoruz (gerçek senaryo)

Deprem oldu, internet yok. Gönüllü ya da AFAD kurtarıcısı bir bina kartına bağlanıyor, kurtarıcı
listesinde SOS'ları görüyor. Birine dokunup **"Yön bul"** diyor. Telefon, internet ve harita olmadan,
**büyük bir okla** kazazedenin konumunu gösteriyor: "~240 m · Kuzeydoğu · Düz ilerle". Kurtarıcı
yürüdükçe ok döner, mesafe azalır. GPS'in şaşma sınırına girince ekran sayı göstermeyi bırakır ve
"**Kişi bu çevrede (±20 m) · 3. KAT**" moduna geçer; buradan sonrası seslenme ve gözle arama.

Neden bu tasarım:
- Ok + mesafe, kurtarıcıyı **sokağa ve binaya** kadar hızlı getirir (en çok zaman burada kaybedilir).
- Son metrelerde GPS ±10-30 m şaşar. Yanlış bir "8 m" göstermek kurtarıcıyı yanlış enkaza
  yönlendirir; bu yüzden o noktada sayı yerine **belirsizlik alanı** gösterilir. Bu, ekranın en önemli kuralı.

---

## 2. Paketler ve izinler

| Paket | Durum | Ne için |
|---|---|---|
| `geolocator` | **Zaten var** | Kurtarıcının konumu ve doğruluğu |
| `flutter_compass` | **Eklenecek** (önce ekibe haber ver) | Telefonun baktığı yön (pusula) |

- Konum izni uygulamada zaten isteniyor; yeni manifest izni gerekmiyor. `flutter_compass` izin istemez.
- **`flutter_compass` derlenmezse** (eski Android Gradle ayarı vb.): `sensors_plus` ekle ve yönü
  kendin hesapla (bkz. §6.3). Derleme sorunuyla 15 dakikadan fazla uğraşma, yedeğe geç.

---

## 3. Klasör yapısı

```
mobile/lib/features/emergency/rescuer/
  direction/
    geo_math.dart          # mesafe, yön açısı, 8 yön adı, yuvarlama (saf Dart, test edilebilir)
    heading_source.dart    # pusula akışı + yumuşatma + kalibrasyon durumu (+ GPS yön yedeği)
    target.dart            # REC'ten hedef çıkarma (GPS mi, bina kartı mı, yok mu)
    direction_screen.dart  # "Yön bul" ekranı
    direction_controller.dart  # konum + pusula + hedefi birleştirir, ekran durumunu üretir
```

`geo_math.dart` saf fonksiyonlardan oluşsun; birim testleri en az mesafe ve yön için yazılsın (§10).

---

## 4. Veri: hedef `REC` satırından gelir

Ana belge §8.2'deki `REC` ayrıştırıcısını kullan. Bu ekranın kullandığı alanlar:

```
REC <KISI> <DURUM> <SURUM> <TC_KOD|-> <BINA_KART> <BINA_KONUM> <GPS|-> <DOGRULUK_M> <IHTIYAC_HEX> <KISI_SAYISI> <KAT|-> <DK_ONCE> <ATLAMA> <OTOMATIK> <ad|->|<not>
```

| Alan | Kullanım |
|---|---|
| `GPS` | Kazazedenin SOS anındaki telefon konumu, `lat,lng` (5 ondalık) ya da `-` |
| `DOGRULUK_M` | GPS'in kaç metre şaşabileceği. **10'un katına yukarı yuvarlanmış** gelir. `0` = bilinmiyor |
| `BINA_KONUM` | SOS'un girdiği bina kartının kurulumda girilmiş konumu, `lat,lng` ya da `-` |
| `BINA_KART` | Bina kartının 12 haneli kimliği |
| `KAT` | Kat (sayı, eksi olabilir: bodrum) ya da `-` |
| `DK_ONCE` | Bağlı kartın bu kaydı en son ne zaman güncellediği (dakika). **GPS'in yaşı değildir**; ekranda "kayıt X dk önce güncellendi" de |
| `DURUM` | `YARDIM`, `OLASI_MAHSUR`, `EKIP_YOLDA`, `GUVENDE`, ... |
| `ad`, `not`, `IHTIYAC_HEX`, `KISI_SAYISI`, `OTOMATIK` | Ekranın üst başlığı |

### 4.1 Hedef seçimi (`target.dart`)

Sırayla:
1. **`GPS` varsa:** hedef = GPS. Hedef belirsizliği `targetAcc = DOGRULUK_M > 0 ? DOGRULUK_M : 50`
   (bilinmiyorsa kötü varsay). Etiket: "Kazazedenin telefon konumu".
2. **`GPS` yok, `BINA_KONUM` varsa:** hedef = bina kartı. `targetAcc = 30` (kart binanın bir yerinde).
   Etiket: "**Telefon konumu yok: kişinin bağlı olduğu bina kartına yönlendiriliyor**".
3. **İkisi de yok:** ok gösterme. Ekranda: "Bu kişi için konum bilgisi yok. SOS'u bina kartı
   `F024F9B15A00` iletti. Kartın bağlı olduğu binayı yerel ekiplere sorun." ve kişi bilgisi.

`GPS` ile `BINA_KONUM` ikisi de varsa ve aralarındaki mesafe 300 m'den fazlaysa küçük bir uyarı göster:
"Telefon konumu ile bina kartı birbirinden uzak; telefon konumu eski olabilir." (Kişi SOS'tan
önce yer değiştirmiş ya da telefon eski bir konum vermiş olabilir.) Hedef yine GPS olsun.

---

## 5. Hesaplar (`geo_math.dart`)

### 5.1 Mesafe (haversine) ve yön açısı

```dart
import 'dart:math' as m;

const _r = 6371000.0; // Dünya yarıçapı, metre
double _rad(double d) => d * m.pi / 180;
double _deg(double r) => r * 180 / m.pi;

/// İki nokta arası düz mesafe (metre).
double distanceM(double lat1, double lon1, double lat2, double lon2) {
  final dLat = _rad(lat2 - lat1), dLon = _rad(lon2 - lon1);
  final a = m.pow(m.sin(dLat / 2), 2) +
      m.cos(_rad(lat1)) * m.cos(_rad(lat2)) * m.pow(m.sin(dLon / 2), 2);
  return 2 * _r * m.asin(m.sqrt(a));
}

/// 1. noktadan 2. noktaya yön, gerçek kuzeye göre 0..360 derece (0 = kuzey, 90 = doğu).
double bearingDeg(double lat1, double lon1, double lat2, double lon2) {
  final y = m.sin(_rad(lon2 - lon1)) * m.cos(_rad(lat2));
  final x = m.cos(_rad(lat1)) * m.sin(_rad(lat2)) -
      m.sin(_rad(lat1)) * m.cos(_rad(lat2)) * m.cos(_rad(lon2 - lon1));
  return (_deg(m.atan2(y, x)) + 360) % 360;
}

/// -180..180 aralığına getir.
double wrap180(double a) => ((a + 540) % 360) - 180;
```

### 5.2 Okun açısı

```
okAçısı = wrap180(hedefYönü - telefonunBaktığıGerçekYön)
telefonunBaktığıGerçekYön = pusulaManyetikYön + SAPMA
```
- **Manyetik sapma:** pusula manyetik kuzeyi verir, harita gerçek kuzeyi kullanır. Erzincan için
  sapma yaklaşık **+6° (doğu)**. `const kDeclinationDeg = 6.0;` olarak sabit tut, yanına yorum yaz
  (NOAA sapma hesaplayıcısıyla doğrulanabilir). 6° fark ok için küçük ama 200 m'de ~20 m kaydırır.
- `flutter_compass` Android'de manyetik yön verir. iOS'ta gerçek yön veriyorsa sapmayı ekleme;
  test ederken bunu kontrol et.
- Ok, ekranda `Transform.rotate(angle: okAçısı * pi / 180)` ile döner. 0° = ok yukarı = "düz ilerle".

### 5.3 Yön adları ve talimat

- **8 yön adı** (gerçek kuzeye göre hedef yönünden): 0° Kuzey, 45° Kuzeydoğu, 90° Doğu,
  135° Güneydoğu, 180° Güney, 225° Güneybatı, 270° Batı, 315° Kuzeybatı. `((b + 22.5) % 360) ~/ 45`.
- **Talimat** (okAçısı'na göre, kurtarıcının diliyle):

| okAçısı | Talimat |
|---|---|
| -25..+25 | **Düz ilerle** |
| +25..+70 | Hafif sağa |
| +70..+135 | **Sağa dön** |
| -70..-25 | Hafif sola |
| -135..-70 | **Sola dön** |
| diğer | **Arkana dön** |

### 5.4 Mesafe yazımı (yuvarla, sahte hassasiyet gösterme)

| Mesafe | Gösterim |
|---|---|
| < 200 m | 10'un katı: "~120 m" |
| 200 m - 1 km | 50'nin katı: "~450 m" |
| ≥ 1 km | bir ondalık: "~1,4 km" (Türkçe virgül) |

### 5.5 Belirsizlik ve "bu çevrede" modu (en önemli kural)

```
toplamBelirsizlik = targetAcc + kurtarıcınınGpsDoğruluğu   (geolocator Position.accuracy)
sınır = max(toplamBelirsizlik, 15)
```
- **mesafe > sınır** → **YÖN modu**: ok + "~240 m · Kuzeydoğu" + talimat.
- **mesafe ≤ sınır** → **ÇEVRE modu**: ok ve sayı **gizlenir**. Büyük yazı: "**Kişi bu çevrede**",
  altında "±{sınır} m", kat, bina kartı, arama ipuçları (§7.3).
- **Titremeyi önle (histerezis):** ÇEVRE moduna `mesafe ≤ sınır` olunca gir, ancak
  `mesafe > sınır × 1,3` olunca çık.

---

## 6. Sensörler (`heading_source.dart`)

### 6.1 Konum (geolocator)

- Ekran açıkken: `Geolocator.getPositionStream(locationSettings: LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 1))`.
- Açılışta hemen `Geolocator.getLastKnownPosition()` ile başla, sonra akışı bekle.
- **İnternet yok, ilk konum 30 sn - 2 dk sürebilir.** O sürede: "**Konumunuz aranıyor… Açık alana
  çıkın, gökyüzünü görün.**" + dönen gösterge. Hedef bilgisi yine görünsün.
- `accuracy > 50 m` ise sarı uyarı: "Konumunuz zayıf (±{acc} m)".
- Konum servisi kapalıysa: "Konum kapalı" + ayarları açan buton. İzin reddedildiyse aynı şekilde.
- Ekran kapanınca (`dispose`) akışı **mutlaka** kapat: pil.

### 6.2 Pusula (flutter_compass)

- `FlutterCompass.events` → `heading` (derece) ve `accuracy`.
- `FlutterCompass.events == null` ise telefonda pusula yok → §6.4 yedeği.
- **Yumuşatma:** açılar 359→0 geçişinde zıplamasın diye **sin/cos üzerinden** ortalama al:
  ```dart
  // her yeni okumada (alpha = 0.2):
  s = s * (1 - alpha) + m.sin(_rad(h)) * alpha;
  c = c * (1 - alpha) + m.cos(_rad(h)) * alpha;
  smooth = (_deg(m.atan2(s, c)) + 360) % 360;
  ```
- Ok çizimi saniyede en fazla ~20 kez güncellensin; daha sık gerekmez.
- **Kalibrasyon:** `accuracy` null değilse ve 30°'den büyükse ya da okuma çok oynuyorsa üstte sarı
  şerit: "**Pusula kalibre değil: telefonu havada 8 çizerek birkaç kez sallayın.**"
- **Demir/beton uyarısı:** Ekranın altında sabit küçük not: "Enkaz demiri pusulayı şaşırtabilir;
  ok tutarsızsa birkaç adım açığa çıkın."
- Telefon **yatay** tutulmalı: ilk açılışta bir kez "Telefonu yere paralel tutun" ipucu göster.

### 6.3 Pusula paketi yoksa: `sensors_plus` ile yön

`accelerometerEventStream()` (g) ve `magnetometerEventStream()` (m) ile, telefon yatay tutulurken:
```dart
// Eğim düzeltmeli azimut (Android eksenleri)
final roll = m.atan2(g.y, g.z), pitch = m.atan2(-g.x, g.y * m.sin(roll) + g.z * m.cos(roll));
final xh = mm.x * m.cos(pitch) + mm.y * m.sin(roll) * m.sin(pitch) + mm.z * m.cos(roll) * m.sin(pitch);
final yh = mm.y * m.cos(roll) - mm.z * m.sin(roll);
final heading = (_deg(m.atan2(-yh, xh)) + 360) % 360;
```
Sonra §6.2'deki yumuşatmayı uygula. Bu formülü gerçek telefonda bilinen bir yöne (ör. güneşe ya da
uydu haritadaki bir caddeye) bakarak doğrula; işaret hatası varsa `-yh` → `yh` dene.

### 6.4 Pusula hiç yoksa: yürüyüş yönü

- Kurtarıcı yürürken (`position.speed > 1 m/s` ve `headingAccuracy` makulse) `position.heading`
  yürüme yönüdür; ok buna göre çizilir. Ekranda: "Pusula yok: ok yürüdüğünüz yöne göre. Yürümeye devam edin."
- Durunca (hız < 0,5 m/s) ok yerine yön adı göster: "Hedef **Kuzeydoğu**da".

---

## 7. Mantık katmanı: ekranın beslendiği durum (`direction_controller.dart`)

**Tasarım henüz kesin değil, değişecek. Asıl iş bu mantık katmanı.** Ekran ne kadar değişirse
değişsin, aşağıdaki durum nesnesini okuyup çizmekten başka bir şey yapmasın. Hesap ve karar
mantığının tamamı controller'da, birim testli olsun; widget'lar "aptal" kalsın.

```dart
enum DirMode { noTarget, waitingFix, direction, nearby, resolved }

class DirectionState {
  final DirMode mode;
  // hedef
  final TargetKind targetKind;      // gps, buildingCard, none
  final double? targetAccM;         // §4.1
  final String? warnFarApart;       // GPS ile bina kartı >300 m ayrıysa uyarı metni
  // kurtarıcı
  final double? myAccM;             // geolocator Position.accuracy
  final bool weakFix;               // myAccM > 50
  // hesap sonucu
  final double? distanceM;          // ham mesafe (yalnızca loglama/test için, ekranda yuvarlanmış hali)
  final String? distanceText;       // "~240 m" (§5.4)
  final double? bearingDeg;         // gerçek kuzeye göre hedef yönü
  final String? cardinalText;       // "Kuzeydoğu"
  final double? arrowDeg;           // okun dönüş açısı (-180..180); null = ok çizme
  final String? instruction;        // "Düz ilerle" ... (§5.3); null = gösterme
  final double radiusM;             // §5.5 sınır (nearby modunda "±X m")
  // sensör durumu
  final HeadingSource headingSource;    // compass, sensors, gpsCourse, none
  final bool needsCalibration;
  // kayıt / bağlantı
  final String status;              // REC DURUM
  final bool ekipYoldaByOther;      // EKIP_YOLDA ama bu cihaz ALDIM göndermedi
  final bool cardConnected;
  final int? recordAgeMin;          // DK_ONCE + REC alındığından beri geçen dakika
}
```

### 7.0 Mod geçişleri (durum makinesi)

| Koşul (yukarıdan aşağı ilk tutan) | Mod |
|---|---|
| `DURUM` = `GUVENDE` | `resolved` (ok gizli, "güvende" bilgisi) |
| Hedef yok (§4.1-3) | `noTarget` |
| Kurtarıcının hiç konumu yok | `waitingFix` |
| `mesafe ≤ sınır`, ya da zaten `nearby` iken `mesafe ≤ sınır × 1,3` | `nearby` |
| diğer | `direction` |

- `arrowDeg` yalnızca `direction` modunda ve `headingSource != none` iken dolu. Pusula yoksa ve
  kurtarıcı yürümüyorsa `arrowDeg = null`, `cardinalText` yine dolu (§6.4).
- `instruction`, `arrowDeg` doluysa hesaplanır.
- Controller girdileri: konum akışı, yön akışı, son `REC` ve kart bağlantı durumu. Her girdi
  değişince durumu yeniden hesapla; en fazla ~20 Hz yayınla.
- **Test edilebilirlik:** controller'ı akışlar yerine "şu konum + şu yön + şu REC" verip durum alan
  saf bir `DirectionState compute(...)` fonksiyonu etrafında kur. §10'daki saha senaryolarını bu
  fonksiyonla birim testine de çevir (ör. 300 m'de `direction`, 10 m'de `nearby`, 25 m'den 30 m'ye
  çıkınca hâlâ `nearby`, 40 m'de `direction`).

## 7B. Ekran (`direction_screen.dart`): örnek yerleşim

**Aşağıdaki yerleşimler yalnızca örnektir; tasarım değişecek.** Değişmeyecek olan: hangi bilginin
hangi modda gösterildiği (§7.0) ve §5.5'teki "yakında sayı gösterme" kuralı.

### 7.1 Nereden açılır

- Kurtarıcı listesinde her `REC` kartında **"Yön bul"** butonu (sadece durum `YARDIM`,
  `OLASI_MAHSUR` veya `EKIP_YOLDA` ise).
- Kurtarıcı listesini **kurtarıcıya uzaklığa göre** sıralama seçeneği ekle ("En yakın önce"), her
  satırda "~240 m · KD" yaz. Konum yoksa satır sona gider. Bu, sahada "önce kime gideyim" sorusunu çözer.

### 7.2 YÖN modu yerleşimi

```
┌──────────────────────────────────────┐
│ 🔴 YARDIM · Ali · 2 kişi · 3. KAT     │  ← üst başlık (durum rengi)
│ 🩸 yaralı  💧 su   "enkaz altindayim" │
│ kayıt 4 dk önce güncellendi          │
├──────────────────────────────────────┤
│                                      │
│                 ▲                    │  ← büyük ok (ekran genişliğinin ~%60'ı)
│                ███                   │
│                                      │
│          ~240 m · Kuzeydoğu          │  ← en büyük yazı
│            DÜZ İLERLE                │
│                                      │
│  Hedef: kazazedenin telefon konumu   │
│  Belirsizlik ±30 m · Sizin konum ±6 m│
├──────────────────────────────────────┤
│ [  ALDIM (Ekip yolda)  ]  [ Listeye ]│
└──────────────────────────────────────┘
```

- **Erişilebilirlik ve saha koşulu:** büyük yazı, yüksek kontrast, eldivenle basılabilir butonlar
  (en az 56 dp yükseklik). Güneş altında okunacak; açık tema daha iyi.
- Ekran açıkken telefonun ekranı kapanmasın (varsa `wakelock_plus`; yoksa bu madde atlanabilir).

### 7.3 ÇEVRE modu yerleşimi

```
            KİŞİ BU ÇEVREDE
                ±25 m
               3. KAT
   Bina kartı: F024F9B15A00

  • Durun, sessizlik isteyin, dinleyin.
  • Seslenin: "Sesimi duyan var mı?"
  • Duvara / boruya 3 kez vurun, cevap bekleyin.
  • Kişinin notu: "enkaz altindayim"
```
- Okun yerine hedefin etrafında bir **belirsizlik dairesi** çizimi (kurtarıcı merkezde nokta) olabilir;
  zorunlu değil, yazı yeterli.

### 7.4 Canlı güncellemeler

- Kurtarıcı bağlantısında aynı `KISI` için yeni `REC` gelirse hedefi ve başlığı güncelle.
  - Yeni `GPS` gelirse ok yeni noktaya döner; kısa bir bildirim: "Konum güncellendi".
  - `DURUM` → `GUVENDE`: yeşil şerit "**Bu kişi güvende işaretlendi**", ok gri, "Listeye dön" öne çıkar.
  - `DURUM` → `EKIP_YOLDA` ve bunu **sen** yapmadıysan: turuncu şerit "**Başka bir ekip yolda**". Ok kalır.
- **Kart bağlantısı kopabilir:** kurtarıcı kartın menzilinden çıkınca BLE bağlantısı düşer. Ekran
  **çalışmaya devam eder** (hedef son `REC`'ten saklı). Üstte gri şerit: "Kart bağlantısı yok · son
  bilgi X dk önce". Ekran kart bağlantısına asla bağımlı olmamalı.

### 7.5 "Aldım" butonu

- `ALDIM <KISI>` gönderir (ana belge §8.3). **Kart bağlıyken** aktif; bağlı değilse soluk ve altında
  "Bir karta bağlanınca gönderilebilir".
- Önerilen saha akışı: kurtarıcı kartın yanındayken **önce "Aldım"**, sonra "Yön bul" ile yola çıkar.
  Bunu ilk kullanımda küçük bir ipucuyla göster.
- `ERR bu kartta boyle bir kayit yok` gelirse: "Bu kart bu kaydı bilmiyor; SOS'un geçtiği bir karta bağlanın."

---

## 8. Test için hedef (kart olmadan)

`direction_screen` geliştirirken gerçek SOS beklemek zorunda kalma:
- Geliştirici menüsüne (ya da uzun basınca açılan gizli bir butona) **"Test hedefi"** ekle:
  kurtarıcının **şu anki konumundan 80 m kuzeydoğuya** sahte bir `REC` üretir
  (`DOGRULUK_M=20`, `KAT=2`, ad "Test").
- Bir hedef de `GPS=-` ve `BINA_KONUM` dolu olsun (bina kartı yedeğini test etmek için).
- Bir hedef de ikisi de `-` olsun (konumsuz mesajı test etmek için).
- Bu buton **yayın sürümünde gizli** olmalı (`kDebugMode`).

---

## 9. Öncelik ve "bitti" tanımı

| Öncelik | İş | Bitti sayılır |
|---|---|---|
| **P0** | `geo_math.dart` + testleri | Testler geçiyor (§10) |
| **P0** | `DirectionState compute(...)` + mod geçiş testleri (§7.0) | 300 m → `direction`, 10 m → `nearby`, 30 m'de histerezis, `GUVENDE` → `resolved` testleri geçiyor |
| **P0** | Hedef seçimi (GPS → bina kartı → yok) | Üç test hedefi doğru mesajı gösteriyor |
| **P0** | YÖN modu: ok + mesafe + yön adı + talimat | Dışarıda test hedefine yürüyünce mesafe azalıyor, ok hedefi gösteriyor |
| **P0** | ÇEVRE modu + histerezis | Hedefe ~20 m kalınca sayı kayboluyor, "bu çevrede" çıkıyor, titremiyor |
| **P1** | Kalibrasyon, zayıf konum, konum aranıyor uyarıları | Her biri görünür, ekran çökmez |
| **P1** | Canlı `REC` güncellemesi + kart bağlantısı koptu şeridi | `GUVENDE` gelince yeşil şerit; kart kapatılınca ekran çalışmaya devam ediyor |
| **P1** | Listede "En yakın önce" sıralaması | Mesafeler doğru sırada |
| **P2** | Pusula yoksa yürüyüş yönü yedeği | Pusulasız cihazda (ya da sensör kapalı simülasyonda) ok yürüyüşle çalışıyor |

Süre tahmini: P0 ~1 saat, P1 ~30-45 dk.

---

## 10. Testler

### Birim testleri (`geo_math_test.dart`)
- Aynı nokta → mesafe 0.
- `(39.74000, 39.49000)` → `(39.75000, 39.49000)`: mesafe ≈ **1112 m** (±2), yön ≈ **0°** (kuzey).
- `(39.74000, 39.49000)` → `(39.74000, 39.50000)`: mesafe ≈ **855 m** (±3), yön ≈ **90°** (doğu).
- `wrap180(350 - 10) == -20`, `wrap180(10 - 350) == 20`.
- Yön adı: 44° → Kuzeydoğu, 359° → Kuzey, 180° → Güney.
- Mesafe yazımı: 123 → "~120 m", 467 → "~450 m", 1430 → "~1,4 km".

### Saha testi (gerçek telefon, açık alan)
1. Test hedefini oluştur (80 m KD). Telefonu yatay tut, kendi etrafında dön: ok hep aynı gerçek yönü göstermeli.
2. Oka göre yürü: mesafe düzenli azalmalı, talimat "Düz ilerle" kalmalı.
3. ~20 m kalınca ÇEVRE moduna geçmeli; geri çekilince (~30 m) YÖN moduna dönmeli, arada titrememeli.
4. Telefonu bir arabanın / demir korkuluğun yanına götür: kalibrasyon uyarısı ya da ok sapması gözlenmeli (beklenen davranış).
5. Gerçek kartla: bir telefondan GPS'li SOS ver (`SOS YARDIM ... <lat,lng> 20 ...`), ikinci telefon
   kurtarıcı olarak bağlanıp "Yön bul" desin; ok SOS veren telefonu göstermeli.

---

## 11. Sınırlar (arayüzde ve sunumda dürüst ol)

- Konum, kazazedenin **SOS verdiği andaki** telefon konumudur; kişi sonra yer değiştirmiş olabilir.
- Bina içindeki GPS ±10-50 m şaşabilir; **kat bilgisi GPS'ten gelmez**, kişinin kendi girdiğidir.
- Pusula demir ve beton yanında şaşabilir.
- Son metrelerde yön bulma bu ekranın işi değil; ÇEVRE modu bunu açıkça söyler.
- Sunum cümlesi: "**İnternet ve harita olmadan, kurtarıcının telefonu bir okla kazazedenin binasına
  kadar yol gösterir; GPS'in şaştığı son metrelerde sahte bir sayı yerine dürüstçe arama alanını gösterir.**"

---

## 12. Kaynak bildirimi

README "Kullanılan Kaynaklar" bölümüne ekle: `flutter_compass` (ya da `sensors_plus`), haversine ve
başlangıç yönü formülleri (yaygın coğrafya formülleri), Erzincan manyetik sapma değerinin kaynağı (NOAA).
Bu ekranı yapay zekâ yardımıyla yazdıysan onu da belirt.
