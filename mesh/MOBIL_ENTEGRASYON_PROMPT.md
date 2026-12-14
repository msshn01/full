# Görev: CanMobil uygulamasına "İnternetsiz Acil Durum Ağı" (LoRa mesh) entegrasyonu

> Bu metni olduğu gibi Claude'a (ya da kendine) ver. Kendi başına anlaşılır yazıldı.
> Kart tarafı bitti ve gerçek kartlarda test edildi. Senin işin **sadece Flutter tarafı**.

---

## 0. Önce oku ve uy

1. Repo kökündeki `CLAUDE.md`, `GOREVLER.md` ve `ILERLEME.md` dosyalarını oku. Kurallar oradan geçerli.
   - **14 Aralık 2026 saat 22:00'den sonra commit ve push yok.** Her commit/push öncesi `date` ile saate bak.
   - Commit mesajı `[emergency] kısa açıklama` biçiminde, küçük ve sık commit.
   - Arayüz metinleri Türkçe, kod (sınıf/değişken/fonksiyon adları) İngilizce.
   - Demo hiçbir koşulda çökmemeli: her ekranda yükleme, hata ve "kart yok" durumu ele alınmalı.
2. Kart yazılımının telefonla konuştuğu her şey şu dosyada, Türkçe açıklamalı:
   **`mesh/firmware/main/protocol.h`** → §2 kimlikler, §3 konum, §8 durumlar, §9 hazır mesaj kodları
   ve ihtiyaç maskesi, §10 TC kodu ve kapatma sırrı, §11 Bluetooth yayınları, §12 satır komutları.
   Bu belgedeki her şey oradan alındı. Çelişki görürsen `protocol.h` doğrudur.
3. **Kart yazılımına (`mesh/firmware/`) dokunma.** Protokolde değişiklik gerekiyorsa Musa'ya söyle.
4. Çalışacağın yer: **`mobile/`** (Flutter, Android öncelikli). Yeni kodun tamamı
   **`mobile/lib/features/emergency/`** altında olsun.
   Ortak dosyalara dokunman gerekecek (aşağıda listeli); önce ekibe haber ver, değişikliği küçük tut.

---

## 1. Sistem ne yapıyor (bir paragrafta)

Deprem anında internet ve baz istasyonları çöker. Binalara, toplanma alanlarına ve kurtarma
ekiplerine konan **ESP32 + LoRa (433 MHz) kartları** kendi aralarında kilometrelerce menzilli bir ağ
kurar. Telefon en yakın karta **Bluetooth Low Energy (BLE)** ile bağlanır ve kartla **düz metin
satırlarıyla** konuşur. Kartlar mesajı birbirine aktararak hedefe taşır. Telefonun yaptığı:

- **Sohbet:** kişi kimliğiyle birbirine mesaj atmak (internetsiz WhatsApp gibi).
- **SOS:** yardım çağrısı (konum, ihtiyaçlar, kişi sayısı, kat, not) → kurtarıcılara ve AFAD merkezine ulaşır.
- **Kurtarıcı ekranı:** karttaki yardım kayıtlarını listelemek, "Aldım (ekip yolda)" demek.
- **Yakınını ara:** TC'den türetilen kodla bir kişinin durumunu sormak (konum ASLA dönmez).
- **Yetkili ekranı:** PIN ile giriş, ACİL modu aç/kapat, kayıt kapatma, kart kurulumu.

Kartların rolü: `BINA` (her binada, sabit), `TOPLANMA` (toplanma alanında; oraya bağlanan herkesi
otomatik "güvende" işaretler), `KURTARICI` (ekipte, hareketli), `MERKEZ` (AFAD çadırı, laptopa bağlı).

---

## 2. Paketler ve izinler (ortak dosyalar: önce ekibe haber ver)

### `mobile/pubspec.yaml` eklenecek paketler
| Paket | Ne için |
|---|---|
| `flutter_blue_plus` | BLE tarama, bağlanma, MTU, yazma, bildirim |
| `crypto` | SHA-256 (TC kodu ve kapatma sırrı) |
| `qr_flutter` | Kendi kişi kodunu QR olarak göstermek |
| `mobile_scanner` | Başkasının QR'ını okutmak |
| `permission_handler` | Android 12+ Bluetooth izinlerini istemek |
| (P2) `flutter_ble_peripheral` | Telefonun "buradayım" yayını (bkz. §10) |
| (P2) `flutter_local_notifications` | "Güvende misin?" bildirimi |

`shared_preferences`, `url_launcher`, `geolocator` (SOS'taki GPS konumu) ve `flutter_map` zaten var.

### `mobile/android/app/src/main/AndroidManifest.xml`
```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
```
- `minSdk` en az 21 olmalı (`flutter_blue_plus` şartı); gerekirse `android/app/build.gradle` içinde ayarla.
- İzinleri **normal günde**, uygulamanın Acil sekmesi ilk açıldığında iste; deprem anında izin ekranıyla
  uğraştırma. İzin reddedilirse ekranda nedenini ve "Ayarları aç" butonunu göster.

### `mobile/lib/app/shell.dart`
Acil sekmesinde şu an `EmergencyPlaceholder` (`lib/features/placeholders.dart`) gösteriliyor. Yerine
yeni `EmergencyPage` gelecek. Tek satırlık değişiklik; Emircan'a haber ver.

> **Önemli:** Bluetooth emülatörde ve web'de çalışmaz. Test için **gerçek Android telefon** gerekir
> (`flutter run` ile USB'den). iOS şimdilik kapsam dışı.

---

## 3. Önerilen klasör yapısı

```
mobile/lib/features/emergency/
  emergency_page.dart            # Acil sekmesinin ana ekranı (alt sekmeler / kartlar)
  mesh/
    mesh_protocol.dart           # Sabitler: UUID'ler, durumlar, hazır kodlar, ihtiyaç bitleri, hata metinleri
    mesh_codec.dart              # Satır ayrıştırıcı (gelen satır → Dart nesnesi) + komut üretici
    mesh_link.dart               # BLE katmanı: tara, bağlan, MTU, satır gönder/al, yeniden bağlan
    fake_mesh_link.dart          # Kart olmadan arayüz geliştirmek için sahte kart (aynı arayüz)
    mesh_controller.dart         # ChangeNotifier: bağlantı durumu, kart bilgisi, olay akışı
    identity.dart                # Kişi kimliği, ad, TC kodu, kapatma sırrı
    chat/                        # Kişiler, sohbet listesi, sohbet ekranı, QR göster/okut
    sos/                         # SOS formu, kendi SOS durumum, "Kurtarıldım"
    rescuer/                     # Kurtarıcı listesi, kayıt detayı, Aldım, yakındaki telefonlar
    search/                      # Yakınını ara (TC → durum)
    admin/                       # Yetkili girişi, mod, kapatma, kart kurulumu
```
Durum yönetimi: projede `provider` yok; `AppState` bir `ChangeNotifier` ve `AppScope`
(`InheritedNotifier`) ile dağıtılıyor (`lib/app/app.dart`). Aynı yolu izle: `MeshController extends
ChangeNotifier`, ekranlarda `ListenableBuilder` / `AnimatedBuilder` ile dinle.

---

## 4. BLE katmanı (`mesh_link.dart`): kartla nasıl konuşulur

### 4.1 Kartı bulmak (tarama)
Her kart BLE reklamı yayar:
- **Ad** (scan response): kartın adı, ör. `ACIL-82C0`, `TOPLANMA-B`, `KURTARMA-01`.
- **Üretici verisi** (manufacturer data), şirket kimliği **`0xFFFF`**, veri baytları:
  ```
  'A'(0x41)  'M'(0x4D)  0x01  <rol>  <mod>  <kart kimliği 6 bayt>
  ```
  - `rol`: 0 BINA, 1 KURTARICI, 2 TOPLANMA, 3 MERKEZ
  - `mod`: 0 NORMAL, 1 ACİL
  - Kart kimliği: 6 bayt → metinde 12 büyük harf hex (ör. `F024F99182C0`)
  - `flutter_blue_plus`'ta: `scanResult.advertisementData.manufacturerData[0xFFFF]` → `[0x41,0x4D,0x01,rol,mod,...6 bayt]`.
- **Filtre:** sadece bu imzayı (`41 4D 01`) taşıyanları kart say. Ada güvenme; Android eski adı önbellekte tutabilir.
- Listeyi **RSSI'ye göre** sırala; en güçlü kart en yakındır. Varsayılan olarak en güçlüsüne bağlan.
- Reklamdaki `mod = 1` görülürse uygulama **kriz görünümüne** geçmeli (bkz. §11).

### 4.2 Bağlanmak
1. `connect()` → **`requestMtu(247)`** (Android). MTU büyütülmezse paketler 20 bayta bölünür.
2. Servisleri keşfet. **Nordic UART Service (NUS):**
   | Rol | UUID | Telefon ne yapar |
   |---|---|---|
   | Servis | `6E400001-B5A3-F393-E0A9-E50E24DCCA9E` | |
   | RX | `6E400002-B5A3-F393-E0A9-E50E24DCCA9E` | **yazar** (write / write without response) |
   | TX | `6E400003-B5A3-F393-E0A9-E50E24DCCA9E` | **bildirim alır** (notify) |
3. TX'te bildirimleri aç (`setNotifyValue(true)`). Kart hemen bir `INFO ...` satırı gönderir.
4. İlk komut **`HELLO`** (bkz. §5). `HELLO` olmadan kart SOS/SEND/GUVENDE kabul etmez (`ERR once HELLO`).

### 4.3 Satır kuralları
- Her komut **tek satır**, UTF-8, sonu **`\n`**. (Kart `\n` gelmezse 150 ms sonra da çalıştırır,
  ama hızlı art arda komutlar ancak `\n` ile ayrılır; her zaman `\n` ekle.)
- Bir satır en fazla 256 bayt. MTU-3 (244) bayttan uzun satırı parçalara bölüp sırayla yaz.
- Kartın cevabı **birden fazla bildirime bölünebilir**: gelen baytları bir tampona ekle, her `\n`'de
  bir satır çıkar (`\r` varsa at).
- Alanlar **tek boşlukla** ayrılır. `-` = boş/bilinmiyor.
- Komutlar sıralı gitsin: bir **gönderim kuyruğu** kullan, yazmaları aynı anda yapma.
- Cevaplar komutla eşleşmiş gelmez; her satırı türüne göre (ilk kelime) işle. Beklenen cevap için
  zaman aşımı koy (ör. 5 sn); `ERR ...` gelirse kullanıcıya Türkçe açıklamasını göster (bkz. §12).

### 4.4 Bağlantı politikası
- Bir karta aynı anda **en fazla 4 telefon** bağlanabilir; 5. bağlantı reddedilir. "Kart dolu, birazdan
  tekrar denenecek" göster ve 3-5 sn sonra yeniden dene.
- **NORMAL modda** bağlı kalınabilir.
- **ACİL modda** bağlan → işini yap → ayrıl. Ama sohbet ekranı açıkken bağlı kalmak serbest.
- Bağlantı koparsa otomatik yeniden bağlan ve **yeniden `HELLO` gönder**. Kart, sen yokken gelen
  mesajları ve onayları `HELLO`'dan hemen sonra teslim eder; ayrıca bir "senkron" komutu yok.
- Aynı kişi kimliğiyle ikinci bağlantı açılırsa kart eskisini kapatır.

### 4.5 Sahte kart (`fake_mesh_link.dart`)
Kartlar herkeste yok. `MeshLink` için bir arayüz (abstract class) yaz; gerçek BLE ve sahte iki
uygulaması olsun. Sahte olan, komutlara §5-§9'daki örnek cevapları üretsin (ör. `SEND` → 300 ms sonra
`SENT`, 1 sn sonra `ACK`). Ayarlar'da gizli bir "Sahte kart (demo)" anahtarı ile seçilsin. Böylece
arayüz kart olmadan geliştirilir, sunumda kart arızalanırsa demo yine gösterilebilir.

---

## 5. Kimlik (`identity.dart`)

| Ne | Kural |
|---|---|
| **Kişi kimliği** | İlk açılışta **rastgele 4 bayt** üret (`Random.secure()`), 8 hane **büyük harf hex** (ör. `4AC93586`), `shared_preferences`'ta sakla, bir daha değiştirme. `00000000` olamaz. Telefon numarası ya da TC KULLANILMAZ. |
| **Ad** | `AppState.user?.firstName` (yoksa kullanıcıya sor). Boşluk yerine `_`. En fazla **12 bayt UTF-8** (Türkçe harf 2 bayt): karakter sınırında kes, yarım harf bırakma. |
| **TC kodu** | TC numarası **telefondan hiç çıkmaz**. Ağda 6 haneli kod gezer: `h = SHA-256(TC'nin 11 haneli ASCII metni)`, `kod = (h[0]<<24 \| h[1]<<16 \| h[2]<<8 \| h[3]) % 1000000`, 6 haneye sıfırla doldur. |
| **Kapatma sırrı** | SOS'tan önce **8 rastgele bayt** üret ve sakla. `ozet = SHA-256(sir)`'ın ilk 4 baytı → **8 hex hane**. SOS'ta özet gider; "Kurtarıldım" derken sır (16 hex) gider. Aynı SOS'u güncellerken aynı sırrı kullan; kayıt kapanınca sırrı sil, yeni SOS'ta yenisini üret. |

```dart
import 'dart:convert';
import 'package:crypto/crypto.dart';

String tcCode(String tc11) {
  final h = sha256.convert(ascii.encode(tc11)).bytes;
  final v = ((h[0] << 24) | (h[1] << 16) | (h[2] << 8) | h[3]) & 0xFFFFFFFF;
  return (v % 1000000).toString().padLeft(6, '0');
}

String closeDigest(List<int> secret8) =>
    sha256.convert(secret8).bytes.sublist(0, 4)
        .map((b) => b.toRadixString(16).padLeft(2, '0')).join().toUpperCase();
```
- TC'yi profil ekranında **isteğe bağlı** al (11 hane, TC algoritmasıyla doğrula). Saklarken sadece
  **kodu** sakla; TC'nin kendisini diske yazma.
- Kişi kendi TC'sini girmezse SOS'ta TC kodu yerine `-` gider.

### HELLO
```
HELLO <KISI> <ad> [<ONCEKI_KART|-> [<ONCEKI_KONUM|->]]
HELLO 4AC93586 Musa F024F9918290 39.74000,39.49000
```
- `ONCEKI_KART` / `ONCEKI_KONUM`: bu telefonun **en son bağlandığı kart** ve onun konumu
  (`ID` cevabından saklanır, bkz. aşağı). Farklı bir karta geçtiysen kart eskisine "taşındım" der,
  eski kartta seni bekleyen mesajlar yeni karta gelir. İlk bağlantıda `-`.
- Cevap:
  ```
  ID <KART> <KONUM> <KISI> <ROL> <MOD>
  ID F024F9B15A00 39.74000,39.49000 4AC93586 BINA NORMAL
  ```
  `KART` + `KONUM`'u **"benim kartım"** olarak sakla. QR'da ve bir sonraki `HELLO`'da kullanılır.
  Ardından kayıtlı bir durumun varsa `DURUM_DEGISTI ...` ve sende bekleyen `MSG` / `ACK` satırları gelebilir.

### INFO
Bildirimleri açınca ya da `BILGI` gönderince gelir:
```
INFO <KART> <AD> <ROL> <MOD> <KONUM> <MERKEZ> <TEL_SAYISI> <KAYIT_SAYISI> <HAVA_YUZDE>
INFO F024F99182C0 TOPLANMA-B TOPLANMA ACIL 39.74600,39.49000 39.75200,39.49000 1 2 0.4
```
Ekranın üstünde göster: "Bağlı: **TOPLANMA-B** (toplanma alanı) · ACİL MOD · 2 kayıt". `HAVA_YUZDE`
kanal doluluğu (%), 10'a yaklaşınca "Ağ yoğun" uyarısı göster.

---

## 6. Sohbet (`chat/`), öncelik P0

### 6.1 Kişi ekleme: QR
Mesaj adresi **kişi kimliğidir**. Ama ağın mesajı hızlı taşıması için alıcının **en son bağlı olduğu
kart ve kartın konumu** ("ipucu") da gerekir. QR içeriği:
```
acilmesh:1:<KISI>:<KART|->:<KONUM|->:<ad>
acilmesh:1:4AC93586:F024F9918290:39.74000,39.49000:Musa
```
- "Kodumu göster" ekranı bunu `qr_flutter` ile gösterir, ayrıca metin olarak kopyalanabilir.
  KART ve KONUM, son `ID` cevabından gelir. Henüz bir karta bağlanılmadıysa `-`.
- "Kişi ekle" ekranı `mobile_scanner` ile okutur; elle 8 haneli kimlik girişi de olsun.
- Kişi kaydı (yerel): `kisi, ad, ipucuKart, ipucuKonum, sonGuncelleme`.

### 6.2 Mesaj gönderme
```
SEND <KISI> <IPUCU_KART|-> <IPUCU_KONUM|-> <HAZIR_KOD> [metin]
SEND 22222222 F024F9B15A00 39.74600,39.49000 0 merhaba, iyi misin
SEND 22222222 F024F9B15A00 39.74600,39.49000 1                     ← sadece hazır mesaj "İyiyim"
```
- Metin **en fazla 48 bayt UTF-8** (Türkçe harf 2 bayt). Yazarken sayaç göster, karakter sınırında kes.
- `HAZIR_KOD` 0 = yok. Metin boş ve kod 0 ise kart `ERR bos mesaj` der.
- Metin boşlukla devam edebilir (satırın geri kalanı metindir).
- İpucu bilinmiyorsa `-` gönder: mesaj yine gider ama ~1 dakika gecikebilir.

### 6.3 Mesajın durumu (tik işaretleri)
| Kartın satırı | Anlamı | Göster |
|---|---|---|
| `SENT <MSGID> <KISI>` | Karta ulaştı, ağa çıktı | ✓ (gri) |
| `STORED <MSGID> <KISI> <KART> <KONUM> <ATLAMA>` | Alıcının kartına ulaştı, alıcı şu an bağlı değil; bağlanınca iletilecek | ✓✓ (gri) "İletilecek" |
| `ACK <MSGID> <KISI> <KART> <KONUM> <ATLAMA> <ad>` | Alıcının telefonuna ulaştı | ✓✓ (mavi) |
| `TIMEOUT <MSGID> <KISI>` | ~2,5 dk içinde cevap yok | ❗ "Ulaşılamadı", "Tekrar dene" butonu |

- `SEND` komutu senin mesajına bir numara taşımaz. Kart numarayı `SENT` ile verir: **o kişiye giden
  ve henüz `SENT` almamış en eski mesajını** bu `MSGID` ile eşleştir. Sonraki `STORED`/`ACK`/`TIMEOUT`
  satırlarını `MSGID` ile bul.
- **`ACK` ve `STORED`'daki `KART` + `KONUM`, alıcının güncel ipucudur: kişi kaydını hemen güncelle.**
  Kişi yer değiştirince adres böyle kendiliğinden düzelir.
- Tekrar denemeyi **kart yapar**. Uygulama `TIMEOUT` gelmeden aynı mesajı yeniden göndermesin.
- `ATLAMA`: mesaj kaç karttan geçti. Detayda "3 kart üzerinden ulaştı" diye göstermek etkileyici.

### 6.4 Mesaj alma
```
MSG <MSGID> <KIMDEN> <KART> <KONUM> <ATLAMA> <HAZIR_KOD> <ad>|<metin>
MSG CBB3 22222222 F024F9B15A00 - 0 0 Ali|merhaba Musa
```
- `<ad>|<metin>`: **ilk `|`'den böl**; ad boşluksuzdur, metin boşluk ve `|` içerebilir.
- `HAZIR_KOD` > 0 ise metnin üstünde hazır mesajı (§9 tablosu) göster.
- Gönderen kişilerinde yoksa "Yeni kişi: Ali (22222222)" olarak ekle; `KART`+`KONUM` onun ipucudur.
- Aynı `MSGID` + `KIMDEN` iki kez gelirse tekini göster.

### 6.5 ACİL modda mesaj hakkı (jeton)
- ACİL modda serbest metinli mesaj başına **1 jeton** harcanır. En fazla 5 jeton; 5 dakikada 1 dolar
  (kanal yoğunsa 10 dakikada 1). **Sadece hazır mesaj** (metin boş) jeton harcamaz.
- Kart her serbest mesajda `JETON <KALAN> <SONRAKI_SN>` gönderir. `JETON` komutuyla da sorulabilir.
  Ekranda "3 mesaj hakkın kaldı · yenisi 2 dk sonra" göster.
- `ERR mesaj hakkin doldu, N sn sonra yeni hak` → gönder butonunu kapat, geri sayım göster,
  hazır mesaj butonlarını öne çıkar.
- `ERR kanal cok yogun: sadece hazir mesaj gonderilebilir` → metin kutusunu kapat, sadece hazır mesajlar.
- NORMAL modda jeton yok.

---

## 7. SOS (`sos/`), öncelik P0

### 7.1 Form
Büyük kırmızı "YARDIM İSTE" butonu → kısa form (her alan isteğe bağlı, tek dokunuşla gönderilebilmeli):
- **İhtiyaçlar** (çoklu seçim çipleri) → 16 bitlik maske, 4 hane hex:
  | Bit | Değer | Metin |
  |---|---|---|
  | 0 | 0x0001 | Enkaz altındayım |
  | 1 | 0x0002 | Yaralıyım |
  | 2 | 0x0004 | Mahsur kaldım (bina ayakta, çıkamıyorum) |
  | 3 | 0x0008 | Yanımda yaralı var |
  | 4 | 0x0010 | Su |
  | 5 | 0x0020 | İlaç |
  | 6 | 0x0040 | Barınma / battaniye |
  | 7 | 0x0080 | Gıda |
  | 8 | 0x0100 | Bebek maması / bez |
  | 9 | 0x0200 | Gaz kokusu var |
  | 10 | 0x0400 | Yangın var |
  | 11 | 0x0800 | Bina çökmek üzere |
  | 12 | 0x1000 | Engelli / yatalak birey var |
  | 13 | 0x2000 | Çocuk yalnız |
  | 14 | 0x4000 | Yaşlı yalnız |
- **Kişi sayısı** (0-255), **kat** (-10…100, bilinmiyorsa `-`), **kısa not** (en fazla 48 bayt).
- **Konum:** `geolocator` ile al, en fazla 10 sn bekle; alınamazsa `-` gönder. Kartın kendi konumu
  zaten ekleniyor, yani GPS yoksa da kurtarıcı binayı bilir.
- **TC kodu:** profilde varsa otomatik.

### 7.2 Komut
```
SOS <YARDIM|OLASI_MAHSUR> <TC_KOD|-> <KAPATMA_OZETI|-> <GPS|-> <DOGRULUK_M> <IHTIYAC_HEX> <KISI_SAYISI> <KAT|-> <ZAMAN_UNIX|-> [not]
SOS YARDIM 482915 9F3A11C2 39.74713,39.49048 30 0011 2 3 1765720000 sol daire, kapı sıkıştı
```
- Tür: kullanıcı bastıysa `YARDIM`. `OLASI_MAHSUR` sadece otomatik SOS içindir (§10).
- `GPS`: 5 ondalık, virgül, boşluksuz (`39.74713,39.49048`). Yoksa `-`.
- `DOGRULUK_M`: GPS doğruluğu (metre, tam sayı). GPS yoksa `0`.
- `ZAMAN_UNIX`: telefonun saati, saniye (`DateTime.now().millisecondsSinceEpoch ~/ 1000`).
- **Aynı komut tekrar gönderilirse SOS güncellenir** (sürüm artar): "su bitti" gibi değişikliklerde
  formu tekrar göndermek yeterli. Aynı kapatma sırrını kullan.

### 7.3 Cevaplar ve "benim SOS'um" ekranı
| Satır | Anlamı | Göster |
|---|---|---|
| `SOS_OK <MSGID> <SURUM>` | Karta ulaştı, yayılıyor | "Yardım çağrın ağa iletildi" |
| `MOD ACIL` | İlk SOS ağı ACİL moda aldı | Kriz görünümü (§11) |
| `MERKEZ_ALDI <KISI>` | AFAD koordinasyon merkezine ulaştı | "AFAD merkezine ulaştı ✓" |
| `DURUM_DEGISTI <KISI> <DURUM> <KIM>` | Durum değişti | Aşağıdaki tablo |

`DURUM_DEGISTI` örnekleri: `DURUM_DEGISTI 4AC93586 EKIP_YOLDA 2` → **"Bir kurtarma ekibi sana doğru
geliyor"** (büyük, yeşil, titreşimli). `... GUVENDE 4` → "Toplanma alanında güvende olarak işaretlendin".

SOS sonrası ekran: durum kartı + "SOS'u güncelle" + **"Kurtarıldım / Güvendeyim"** butonu.
Bağlantı kopsa da durumu yerelde sakla ve yeniden bağlanınca gelen `DURUM_DEGISTI` ile güncelle.

### 7.4 Kurtarıldım
```
GUVENDE <KAPATMA_SIRRI 16 hex>
GUVENDE 0011223344556677
```
- Cevap `OK GUVENDE` (ardından `DURUM_DEGISTI ... GUVENDE 1`).
- `ERR kapatma sirri yanlis veya eksik` → sır kaybolmuşsa: "Toplanma alanındaki görevliye ya da
  kurtarıcıya bildir" de. Toplanma kartına bağlanmak da kişiyi otomatik güvende işaretler.
- Aktif SOS'u yoksa `GUVENDE` sırsız da gönderilebilir ("Güvendeyim" butonu).

---

## 8. Kurtarıcı ekranı (`rescuer/`), öncelik P1

**Herkes kurtarıcı olabilir** (gönüllü vatandaş da). Ayarlar'da "Kurtarıcı modu" anahtarı.

### 8.1 Bağlanırken sıra önemli
```
KURTARICI          ← HELLO'dan ÖNCE gönder
HELLO 33333333 Ekip
LISTE
```
Toplanma kartı `HELLO` diyen herkesi "güvende" işaretler; kurtarıcıyı işaretlememesi için
`KURTARICI` önce gelmeli. Cevap `OK KURTARICI`. Bu bağlantıya artık **yeni SOS ve durum
değişiklikleri anında `REC` satırı olarak gelir**.

### 8.2 Kayıt listesi
`LISTE` → her kayıt için bir `REC`, sonunda `LISTE_SON <ADET>`. Sıra: önce tehlikede, sonra
bilinmiyor, sonra güvende.
```
REC <KISI> <DURUM> <SURUM> <TC_KOD|-> <BINA_KART> <BINA_KONUM> <GPS|-> <DOGRULUK_M> <IHTIYAC_HEX> <KISI_SAYISI> <KAT|-> <DK_ONCE> <ATLAMA> <OTOMATIK> <ad|->|<not>
REC 22222222 YARDIM 1 482915 F024F9B15A00 - - 0 0011 2 3 1 0 0 Ali|enkaz altindayim
```
- Satırı boşlukla böl: `REC` dahil **ilk 15 parça** sabit alanlardır (`REC` + 14 alan). **Geri kalan
  her şey** `<ad>|<not>`: ilk `|`'den böl (not boş olabilir ve boşluk içerebilir, ad `-` olabilir).
- `TC_KOD` 6 hane ya da `-`; `KAT` sayı ya da `-`; `DOGRULUK_M` metre (0 = bilinmiyor);
  `DK_ONCE` bu kartın kaydı en son ne zaman güncellediği (dakika); `ATLAMA` kaç karttan geçtiği.
- Liste kartı: durum rengi (§9), ad, ihtiyaç ikonları (maskeden), "2 kişi · 3. kat", "1 dk önce",
  `OTOMATIK=1` ise **"Otomatik: telefon cevap vermiyor"** rozeti.
- Konum: önce `GPS` (varsa, doğruluğuyla), yoksa `BINA_KONUM` ("Bina kartının yanı"). Kendi
  konumuna mesafe ve yön göster. İnternet olmayabilir: `flutter_map` varsa kullan ama harita karoları yüklenmezse de çalışsın; mesafe + yön oku yeter.
- Aynı `KISI` için yeni `REC` gelince eskisini değiştir (sürüm büyük olan kazanır).

### 8.3 Aldım
```
ALDIM <KISI>        → OK ALDIM
```
Kişinin telefonuna "Ekip yolda" gider. Hatalar: `ERR bu kartta boyle bir kayit yok`, `ERR kisi zaten guvende`.

### 8.4 Yakındaki telefonlar (P2)
```
YAKIN
GORULEN <KISI> <DURUM> <RSSI_ORT> <RSSI_EN_IYI> <ILK_DK> <SON_DK> <SAYI> <PIL> <HAREKET>
YAKIN_SON <ADET>
```
Kartın yakınında "buradayım" yayını duyulan telefonlar (§10). "35 dk'dır burada, hareketsiz, pil %20"
gibi göster. Bu sadece **ipucu**, karar değil; arayüzde öyle yaz.

---

## 9. Ortak tablolar

### Durumlar (`DURUM` alanı metin olarak gelir)
| Metin | Türkçe | Renk / grup |
|---|---|---|
| `BILINMIYOR` | Bilgi yok | gri |
| `CEVAPSIZ` | "Güvende misin?" sorusuna cevap vermedi | sarı |
| `YARDIM` | Yardım istiyor | kırmızı (tehlikede) |
| `OLASI_MAHSUR` | Muhtemelen mahsur (otomatik) | kırmızı (tehlikede) |
| `EKIP_YOLDA` | Ekip yolda | turuncu (tehlikede) |
| `GUVENDE` | Güvende | yeşil |
| `IZLENIYOR` | Güvendeydi, tekrar riskli yerde görüldü | sarı (tehlikede) |

### Durumu kim değiştirdi (`KIM`)
1 kişinin kendisi · 2 kurtarıcı · 3 yetkili · 4 toplanma alanı · 5 kart

### Hazır mesaj kodları (`HAZIR_KOD`)
| Kod | Metin | Kod | Metin |
|---|---|---|---|
| 1 | İyiyim | 13 | Gıda lazım |
| 2 | Toplanma alanındayım | 14 | Bebek maması / bez lazım |
| 3 | Enkaz altındayım | 20 | Gaz kokusu var |
| 4 | Yaralıyım | 21 | Yangın var |
| 5 | Mahsur kaldım (bina ayakta, çıkamıyorum) | 22 | Bina çökmek üzere |
| 6 | Yanımda yaralı var | 30 | Engelli / yatalak birey var |
| 10 | Su lazım | 31 | Çocuk yalnız |
| 11 | İlaç lazım | 32 | Yaşlı yalnız |
| 12 | Barınma / battaniye lazım | | |

Sohbet ekranında bu kodlar tek dokunuşla gönderilen butonlar olsun ("İyiyim", "Toplanma alanındayım"
en üstte). Afette insanlar yazmak yerine bunlara basar ve jeton harcamazlar.

### Konum biçimi
`39.74713,39.49048` (5 ondalık, virgül, boşluk yok). Bilinmiyorsa `-`. Dart'ta
`'${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}'`.

---

## 10. "Güvende misin?" ve "buradayım" yayını, öncelik P2 (zaman kalırsa)

Kartın gücü, telefon karta bağlı olmasa da kişiyi "duyabilmesi". Akış:
1. Telefon arka planda tarama yaparken bir kartın reklamında **`mod = 1` (ACİL)** görür.
2. Bildirim: **"Deprem bölgesindesin. Güvende misin?"** → [Güvendeyim] [Yardım lazım].
   - Güvendeyim → karta bağlan, `HELLO`, `GUVENDE`.
   - Yardım lazım → SOS formu.
3. Bu arada telefon kendi **"buradayım" yayınını** başlatır (bağlantı gerekmez). Üretici verisi, şirket kimliği `0xFFFF`:
   ```
   'A'(0x41) 'M'(0x4D) 0x02 <kişi 4 bayt, LITTLE-ENDIAN> <durum (§8 sayısı)> <pil %> <bayraklar>
   ```
   - Kişi `4AC93586` → baytlar `86 35 C9 4A`.
   - Durum sayısı: 0 BILINMIYOR, 1 CEVAPSIZ, 2 YARDIM, 3 OLASI_MAHSUR, 4 EKIP_YOLDA, 5 GUVENDE, 6 IZLENIYOR.
   - Bayraklar: bit0 = telefon hareket ediyor (ivmeölçer), bit1 = kurtarıcı telefonu.
   - `flutter_ble_peripheral` ile yayınlanır. Pil için kısa aralıklı değil, ~10 sn'de bir yeterli.
4. Soru **10 dakika cevapsız** kalırsa ve telefon hareketsizse durum baytını **3 (OLASI_MAHSUR)**
   yap. Bunu duyan bina kartı kişi adına **otomatik SOS** oluşturur.
5. Kişi toplanma alanına gidince oradaki kart bu yayını duyar ve kişiyi **otomatik güvende** işaretler.

Bu kısım Android'de ön plan servisi (foreground service) ve pil tasarrufu muafiyeti ister. Hackathon
için **uygulama açıkken** çalışması yeterli; sunumda "arka planda da çalışacak" diye anlatılır.

---

## 11. Kriz modu ile birleşme

Uygulamada kriz modu şu an sunucudan geliyor (`lib/core/server/city_mode_sync.dart` →
`AppState.setCityMode`). Mesh ikinci bir kaynak:
- Kartın reklamında `mod = 1`, ya da kart `MOD ACIL` / `INFO ... ACIL` / `ID ... ACIL` derse →
  `AppScope.read(context).setCityMode(CityMode.crisis, message: 'İnternetsiz acil durum ağı aktif')`.
- **İkisinden biri ACİL derse kriz.** Kartta `MOD NORMAL` görmek tek başına krizi kapatmasın;
  sunucu da NORMAL ise kapansın. `AppState`/`city_mode_sync.dart` Emircan'ın; değişiklik gerekirse ona haber ver.
- Kriz görünümünde Acil sekmesinin en üstünde: bağlı kart, "YARDIM İSTE", "Güvendeyim", hazır mesajlar.

---

## 12. Yetkili ekranı (`admin/`), öncelik P1

Ayarlar'da gizli giriş (ör. sürüm yazısına 5 kez dokun). **PIN şimdilik `2026`** (tüm kartlarda aynı).
PIN'i telefonda **saklama**; her girişte sor. Giriş bağlantıya özeldir: bağlantı koparsa tekrar `YETKILI`.

```
YETKILI 2026                    → OK YETKILI
                                → ERR PIN yanlis (3 deneme kaldi)
                                → ERR PIN yanlis, kart 300 sn kilitlendi   (5 yanlışta; kart bağlantıyı koparır)
                                → ERR cok fazla yanlis deneme, N sn bekle
MOD ACIL | MOD NORMAL           → OK MOD   (imzalı, tüm ağa yayılır; "Emin misin?" onayı iste)
KAPAT <KISI>                    → OK KAPAT (kaydı güvende yap)
GORULDU <TC_KOD>                → OK GORULDU (toplanma alanında gözle görüldü; görevli TC'yi yazar, telefon koda çevirir)
```

**Kart kurulumu** (belediye için, P2):
```
KUR ROL <BINA|KURTARICI|TOPLANMA|MERKEZ>
KUR AD <ad>                      (boşluksuz, en fazla 23 bayt, ör. ACIL-FATIH-12)
KUR KONUM <lat,lon>              ("Konumu buraya ayarla": telefonun GPS'i. YÖNLÜ AKTARMA İÇİN ŞART)
KUR MERKEZ <lat,lon|->           (AFAD merkezinin konumu)
```
Her başarılı `KUR` sonrası `OK KUR <ALAN>` ve güncel `INFO` gelir. Bu ekranda `KUR PIN`, `KUR WIFI`,
`KUR SUNUCU`, `KUR DEMO` gösterme (test amaçlı, Musa terminalden yapar).

Yetkisiz denemede: `ERR yetkili girisi gerekli (YETKILI <PIN>)`.

---

## 13. Yakınını ara (`search/`), öncelik P1

TC gir (11 hane, doğrula) → telefon koda çevirir → `ARA <TC_KOD>`:
```
ARA 482915
SONUC 482915 YARDIM_BEKLIYOR 1
```
| Sonuç | Göster |
|---|---|
| `IYI` | 🟢 "Güvende olarak işaretlenmiş (N dk önce)" |
| `YARDIM_BEKLIYOR` | 🔴 "Yardım bekliyor, ekipler haberdar" |
| `EKIP_YOLDA` | 🟠 "Kurtarma ekibi yolda" |
| `HABER_YOK` | 🟡 "Bu kartta henüz haber yok" (son alan `-`) |

**Konum asla gösterilmez** (kart zaten göndermez). TC'yi kaydetme; ekrandan çıkınca sil.
Not: sonuç sadece bağlı olunan kartın bildikleridir. "Başka bir karta yakınken tekrar deneyebilirsin" yaz.

---

## 14. Hata satırları ve Türkçe karşılıkları

Kart `ERR <açıklama>` döner (ASCII, Türkçe karakter yok). Kullanıcıya şöyle göster:
| Kart | Kullanıcıya |
|---|---|
| `ERR once HELLO` | (uygulama hatası: HELLO'yu otomatik gönder, sonra komutu tekrarla) |
| `ERR bos mesaj` | "Mesaj boş olamaz" |
| `ERR mesaj hakkin doldu, N sn sonra yeni hak` | "Mesaj hakkın doldu. N sn sonra yeni hak. Hazır mesajlar serbest." |
| `ERR kanal cok yogun: sadece hazir mesaj gonderilebilir` | "Ağ çok yoğun, sadece hazır mesaj gönderebilirsin" |
| `ERR kayit bellegi dolu` | "Kart dolu, başka bir karta bağlan" |
| `ERR kapatma sirri yanlis veya eksik` | §7.4 |
| `ERR bu kartta boyle bir kayit yok` | "Bu kişi bu kartta kayıtlı değil" |
| `ERR kisi zaten guvende` | "Kişi zaten güvende" |
| `ERR yetkili girisi gerekli ...` | "Bu işlem için yetkili girişi gerekli" |
| `ERR PIN ...`, `ERR cok fazla yanlis deneme ...` | §12 |
| `ERR satir cok uzun` | (uygulama hatası: metni 48 bayta kes) |
| diğer `ERR ...` | Biçim hatası: geliştirici günlüğüne yaz, kullanıcıya "İşlem yapılamadı" |

Bilinmeyen bir satır türü gelirse **çökme**, yok say ve günlüğe yaz.

---

## 15. Yerelde saklanacaklar (`shared_preferences` yeterli)
- Kişi kimliği, ad, TC **kodu** (TC değil)
- Son bağlı kart (`KART`, `KONUM`), son mod
- Kişiler (kimlik, ad, ipucu kart, ipucu konum)
- Sohbet geçmişi (kişi başına son ~100 mesaj, durum işaretleriyle)
- Aktif SOS: form alanları, kapatma sırrı, son durum, `MERKEZ_ALDI` bilgisi

---

## 16. Öncelik sırası ve "bitti" tanımı

| Öncelik | İş | Bitti sayılması için |
|---|---|---|
| **P0** | BLE katmanı + sahte kart | Gerçek karta bağlanıyor, `INFO` ve `ID` ekranda; sahte kartla da aynı ekranlar çalışıyor |
| **P0** | Kimlik + HELLO + yeniden bağlanma | Kopunca kendiliğinden bağlanıp HELLO gönderiyor, bekleyen mesajlar geliyor |
| **P0** | Sohbet (QR, gönder, ✓/✓✓, gelen mesaj, hazır mesajlar, jeton) | İki telefon iki ayrı karttan mesajlaşıyor, ✓✓ görünüyor |
| **P0** | SOS formu + benim SOS'um + Kurtarıldım | SOS gidiyor, `SOS_OK`, `EKIP_YOLDA` ve `GUVENDE` ekranda görünüyor |
| **P1** | Kurtarıcı listesi + Aldım | Kurtarıcı telefonu SOS'u listede görüyor, Aldım deyince SOS verenin ekranında "Ekip yolda" çıkıyor |
| **P1** | Yakınını ara | TC ile durum dönüyor, konum yok |
| **P1** | Yetkili girişi + ACİL/NORMAL + Kapat | PIN 2026 ile giriş, mod değişimi tüm kartlarda görünüyor |
| **P1** | Kriz modu birleşmesi | Kart ACİL deyince uygulama kriz görünümüne geçiyor |
| **P2** | "Güvende misin?" + buradayım yayını + otomatik SOS | Toplanma kartı telefonu bağlanmadan güvende işaretliyor |
| **P2** | Kart kurulum ekranı, YAKIN listesi | |

---

## 17. Gerçek kartlarla test

Elimizde 3 kart var (LILYGO T3, Musa'da). Kimlikleri:
| Kart | Kimlik | Rol | Konum |
|---|---|---|---|
| ACIL-8290 | `F024F9918290` | BINA | (girilmedi) |
| ACIL-5A00 | `F024F9B15A00` | BINA | (girilmedi) |
| TOPLANMA-B | `F024F99182C0` | TOPLANMA | 39.74600,39.49000 |

Kartlar şu an ACİL modda olabilir ve önceki testten kayıtlar (`22222222` Ali, `33333333` Ekip)
içerebilir; testte farklı kişi kimlikleri kullan.

Test senaryosu:
1. Telefon A → ACIL-8290, telefon B → ACIL-5A00. QR ile birbirini ekle, mesajlaş: ✓ → ✓✓ ve ipucu güncellemesi.
2. B bağlantıyı kopar, A mesaj atar → `STORED` (gri ✓✓). B tekrar bağlanır → mesaj gelir, A'ya `ACK`.
3. A SOS gönderir → `SOS_OK`, `MOD ACIL`. B kurtarıcı moduna geçer, `LISTE`'de A'yı görür, Aldım der →
   A'nın ekranında "Ekip yolda".
4. A, TOPLANMA-B'ye bağlanır → A otomatik "güvende" olur (`DURUM_DEGISTI ... GUVENDE 4`).
5. Üçüncü telefon `ARA` ile A'nın TC kodunu sorar → `IYI`.

Kart olmadan Bluetooth'u denemek için Android'de **nRF Connect** uygulaması: kartı bul, NUS servisinde
TX bildirimini aç, RX'e metin yaz (`BILGI`, `HELLO 11111111 Deneme`). Uygulamandaki bir sorunun kartta
mı uygulamada mı olduğunu ayırmak için kullan.

---

## 18. Kaynak bildirimi
README'deki "Kullanılan Kaynaklar" bölümüne eklediğin paketleri (`flutter_blue_plus`, `crypto`, `qr_flutter`, `mobile_scanner`, `permission_handler`, varsa `flutter_ble_peripheral`,
`flutter_local_notifications`) ve kullandığın yapay zekâ aracını yaz. Hackathon kuralı.
