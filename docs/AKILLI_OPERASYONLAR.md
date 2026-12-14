# Akıllı operasyonlar — demo ve veri sözleşmesi

Panel → **Akıllı operasyonlar**. Dört sekme aynı ekran içindedir. Açılışta mevcut kayıtlar okunur;
**Sunum senaryosunu başlat** düğmesi açıkça sentetik veriyle çalışan, tekrar oynatılabilir örneği açar.
Senaryo ortak ihbarları, yol işaretlerini veya kriz modunu değiştirmez.

## 90 saniyelik sunum

1. **Sunum senaryosunu başlat**. Üniversite durağında 45 kişi, ilk araçta 12 boş yer vardır.
2. **Ek seferi simülasyonda onayla**. Boş araç bu durağa ayrılır; aynı araca ikinci atama yapılamaz.
3. Oynat düğmesi / zaman çubuğuyla 30 dakikayı ilerlet. Ek seferli ve sefersiz kuyruk,
   taşınan kişi sayısı ve biriken bekleme yan yana gösterilir. Mavi araç haritada şematik hareket eder.
4. Telefon: **Toplu taşıma → Akıllı ulaşım · simülasyon → Panel sunum senaryosunu göster**.
   Aynı onay 5 saniyelik yenilemeyle görünür. Bu gerçek sefer duyurusu veya FCM bildirimi değildir.
5. **Tuzlama öncelikleri**: hastane bağlantısı örneğinin neden üst sırada olduğunu göster.
6. **Toplanma kapasitesi**: 160/100 dolu alanın 60 kişilik fazlası diğer iki alanın kapasitesine bölünür.
   Bir hedefin saha sayımını artır; önerilerin ve karşılanamayan kişi sayısının değiştiğini göster.
7. **Tekrarlayan sorunlar**: 5 farklı gündeki su/kanalizasyon kayıtlarının aynı bölgede gruplanmasını göster.

## Yerel sunucu ve panel

Mevcut Spring sunucusu yeniden başlatıldığında yeni uçlar yüklenir. Supabase olmadan prova:

```powershell
cd server
# Java 17+ kurulumunun yolunu JAVA_HOME ile seçin.
.\mvnw.cmd spring-boot:test-run "-Dspring-boot.run.main-class=com.bonanzasoft.sehir.LocalDemoServer" "-Dspring-boot.run.arguments=--app.twin.demo-weather=icy"
```

Başka terminalde:

```powershell
cd app
flutter run -d chrome -t lib/main_panel.dart --dart-define=API_BASE_URL=http://localhost:8080 --dart-define=ADMIN_KEY=dev-admin-key
```

`dev-admin-key` sadece yerel varsayılan örnektir; sunucuda ayarlı anahtarla eşleşmelidir.
Telefonda Ayarlar → Sunucu bağlantısı aynı sunucuya bakmalıdır. Mobil değişikliklerin görünmesi için
`mobile/` uygulamasını yeniden derleyin. `mobile/pubspec.yaml` Dart `^3.13.4` ister;
panelin kurulu eski SDK'sı bütün mobil uygulamayı derlemek için yeterli değildir.

## Kamera / kayıtlı video sayımı

Sayım aracı `server/tools/vision/counter.py`. Görüntü bilgisayarda işlenir; sunucuya yalnızca
durak kimliği, sayı, kaynak ve zaman gider. Görüntü veya yüz kaydı yapılmaz.

```powershell
cd server/tools/vision
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
# ADMIN_KEY ortam değişkeni sunucudaki panel anahtarıyla aynı olmalı.
.\.venv\Scripts\python.exe counter.py --source 0 --stop university
```

İlk karede durak bekleme alanını dikdörtgenle seçip Enter'a basın; Q ile çıkın.
Model ağırlığı ilk kullanımda indirilir; internet gerektirmeyen sunum için önceden indirin.
Varsayılan model `yolo11n.pt`, sınıf sadece insan. ByteTrack takibiyle alan içinde en az 3 saniye kalan
görünür kişi sayılır; kısa süre geçenlerin sayılması azaltılır. Örtüşme ve takip kopması ölçüm hatası doğurabilir.

Kayıtlı video ve önceden seçili alan:

```powershell
.\.venv\Scripts\python.exe counter.py --source durak.mp4 --roi 0.1,0.2,0.9,0.95 --stop university
# Sunucu olmadan yalnızca görüntü / sayım kontrolü:
.\.venv\Scripts\python.exe counter.py --source 0 --no-post
```

Panelde **Mevcut kayıtlara dön**: kaynak Kamera veya Kayıtlı video olarak görünür.
Kamera kapanınca sıfır kişi gönderilmez; son sayım 2 dakika sonra bilinmiyor olur.
Onay verilmiş karşılaştırma, onay anındaki sayımı korur; **Sefer simülasyonunu sıfırla** yeni sayımı kullanır.
Gerçek sayımla bile araç filosu ve seferler simülasyondur. Kamera hangi hatta binileceğini belirleyemez;
ilk sürüm tek hatlı durak varsayar. Model görüntüyü sadece sayar; karar motoru deterministik kurallardır.

## Karar kuralları ve sınırlar

- **Ulaşım:** 3 örnek durak, 2 örnek araç. Şoför uygunluğu, boş araç ve ilk sefer kapasite açığı kontrol edilir.
  Düz yaklaşım koridorunda kapalı yol varsa ilgili araç önerilmez; kar/buz durumuna örnek gecikme eklenir.
  Koridor kontrolü gerçek yol ağı rotası değildir. Aynı simülasyonda aynı araç iki durağa atanmaz.
  Tekrar onay idempotenttir; ek araç mevcut ilk seferin yerini almaz.
- **Karşılaştırma:** iki senaryoda aynı ilk kuyruk, dakikada 2 yeni yolcu ve 12 dakikalık düzenli sefer aralığı.
  Otobüsler yalnızca simülasyon anında boş yerleri kadar yolcu alır; kuyruk negatif olamaz.
  Ortalama: 30 dakikada biriken yolcu-dakika / bu süredeki toplam talep. Tamamlanmış yolculukların ortalaması değildir.
  Simülasyonun sonucu gerçek kazanım veya doğrulanmış tahmin olarak sunulmamalıdır.
- **Tuzlama:** ICE 55, SNOW 40, ICE_RISK 25; ana yol +15, yoğun tahmini trafik +10,
  yol adında hastane +15, her yakın açık buzlanma ihbarı +5 (en çok +15), toplam en çok 100.
  İlk 30 yol parçası listelenir. Hastane adının gerçek bağlantı olduğu doğrulanmalıdır.
  Bu bir öncelik sırasıdır; araç kapasitesiyle optimize edilmiş rota veya otomatik ekip görevlendirmesi değildir.
- **Toplanma:** ayrı yetkili saha sayımı, 30 dakika geçerlilik. Bilinmeyen sayım sıfır sayılmaz.
  Fazla kişi, kuş uçuşu mesafeye göre ve hedef kapasiteyi tüketerek dağıtılır.
  Kapalı/buzlu yolun yakınından geçen düz koridorlar elenir. Güvenli, yürünebilir rota garantisi yoktur;
  saha onayı gerekir. Öneri bir rezervasyon veya gerçek kişi transferi değildir.
- **İhbar:** son 30 gün, aynı kategori, ilk kayda en fazla 250 m, en az 3 kayıt.
  En az iki farklı Türkiye takvim günü tekrarlayan sorun adayıdır. Aynı günkü yoğunluk ayrı etiketlenir.
  Çözülen kayıtlar tekrarı tespit için korunur; açık sayı ayrıca verilir. Kök neden veya arıza kesinleştirilmez.
  Kaynak sorgusu en fazla 2000 kayıt döndürür; cihaz bazlı bağımsız kişi sayımı değildir.
- Sayımlar ve onaylar **sunucu belleğindedir**; yeniden başlatmada silinir. Demo ve ölçüm simülasyonları ayrıdır.
  Mevcut ihbar ve yol kayıtları değiştirilmez. Hava kaynağı/demo uyarıları mevcut ikizden aktarılır.

## Yeni uçlar

Panel uçlarının tamamı mevcut `X-Admin-Key` kontrolünü kullanır; mevcut API sözleşmeleri değişmedi.

| Metot / yol | Gövde / davranış |
|---|---|
| `GET /api/panel/operations?demo=false` | Dört modül, kaynak notları, hesaplama zamanı |
| `POST /api/panel/operations/demo/reset` | Demo sayımlarını ve demo araç atamalarını sıfırlar |
| `POST /api/panel/operations/transit/count` | `{stopId, people, source: CAMERA\|VIDEO\|MANUAL, observedAt}` |
| `POST /api/panel/operations/transit/approve` | `{stopId, busId, demo}`; örnek aracı ayırır, değişen öneriye 409 |
| `POST /api/panel/operations/transit/reset` | Ölçüm kullanan sefer simülasyonu onaylarını sıfırlar |
| `POST /api/panel/operations/assembly/count` | `{areaId, people, demo}`; yetkili saha sayımı |
| `GET /api/transit/operations?demo=false` | Herkese açık toplu sayılar ve açıkça etiketli simülasyon; ihbar açıklaması/cihaz/yardım konumu içermez |

Sayım üst sınırları: durak 1000, toplanma alanı 100000. Eksik/negatif sayımlar reddedilir.
Durak ölçüm zamanı son 2 dakika içinde olmalı; eski/sırasız ölçüm kabul edilmez.

## Doğrulama

```powershell
cd server
.\mvnw.cmd "-Dtest=OperationsRulesTest,OperationsHttpTest" test
cd ../app
flutter test
flutter analyze --no-pub
cd ../server/tools/vision
python -m unittest -v test_counter
```

Testler: kuyruk kişi korunumu, bekleme karşılaştırması, kapasitenin çift tahsis edilmemesi,
eski/eksik ölçümler, yol engeli, ihbar tekrar ayrımı, araç çift atama önleme,
HTTP yetkilendirme ve kişisel veri ayrımı, panel etkileşimleri ve mobil simülasyon etiketi.
Mobil yeni bileşen panelin test SDK'sıyla bağımsız olarak da test edilir; bu tüm mobil uygulama derlemesinin yerine geçmez.

Kaynaklar: [Ultralytics bölge sayımı](https://docs.ultralytics.com/guides/region-counting/),
[Ultralytics tracking](https://docs.ultralytics.com/modes/track/), OpenCV,
mevcut OSM/Open-Meteo dijital ikiz verileri. Algılama önceden eğitilmiş YOLO modelidir; bu projede eğitilmemiştir.

### Bu geliştirmede doğrulananlar

- Sunucu: tam test çalışması başarılı (67 test, 4 canlı model testi atlandı); sonrasında eklenen
  iki sınır durumuyla operasyon kural testleri 9/9 geçti. Toplam rapor: 65 başarılı, 4 atlanan test.
- Flutter panel: `flutter analyze --no-pub` temiz; 13 test başarılı. Yeni mobil kartın bağımsız testi dahil.
- `flutter build web --release -t lib/main_panel.dart` başarılı; çıktı `app/build/web`.
- Python: 3 sayım/ROI testi başarılı. Ultralytics 8.4.238 + YOLO11n, paketin yerel `bus.jpg`
  örneğinde 4 kişiyi algıladı; dört ardışık takip adımında bekleme filtresi 4 kişi döndürdü.
  Bu bir doğruluk ölçümü değildir; gerçek durak videosu veya fiziksel kamera ile saha testi yapılmadı.
- Kamera ortamı bu bilgisayarda `server/tools/vision/.venv`, model `server/tools/vision/yolo11n.pt` içinde hazır.
  Bunlar Git'e eklenmez. Kurulu ortam mevcut Torch/OpenCV paketlerini yeniden kullanır.
- Tüm mobil APK derlenmedi: kurulu Flutter 3.27.3 / Dart 3.6.1, mobil projenin Dart `^3.13.4` gereksinimini karşılamıyor.
