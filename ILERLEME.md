# İLERLEME

Herkes yalnızca **kendi bölümünü** günceller. Bu dosya merge çakışmalarını azaltmak için bölümlere ayrılmıştır.

**Ne zaman güncellenir:** Her görev bittiğinde ya da yaklaşık saatte bir.

**Log satırı formatı:** `HH:MM — ne yapıldı / ne yapılıyor`

**"Diğerlerine hazır olanlar":** Başkalarının kullanabileceği hazır parçalar buraya yazılır. Fonksiyon, bileşen ve koleksiyon adlarını belirt.

---

## Genel durum

| Alan | Kişi | Durum | Not |
|---|---|---|---|
| Ortak kurulum | Herkes | 🔨 Devam ediyor | İskelet `main`'de. Kalan: Supabase, Gemini anahtarı, gerçek seed, FCM |
| Günlük kısım + arayüz | Emircan | ✅ Bitti | Flutter uygulaması (`mobile/`): kabuk, tema, ana sayfa kartları, fotoğraflı haberler, kayıt ve ayarlar. Kalan: `app/` ile birleştirme ve Spring API bağlantısı |
| İhbar | İzzet | 🔨 Devam ediyor | Triyaj modeli ve sunucu uçları hazır. Kalan: `CEVRE_DUZENI` kategori listeleri, "Bildirimlerim" ekranı |
| Acil durum | Musa | ⏳ Başlamadı | |
| Panel + LLM | Temel | 🔨 Devam ediyor | Asistan + duyurular hazır |

Durum işaretleri: ⏳ Başlamadı · 🔨 Devam ediyor · ✅ Bitti · 🚧 Engellendi

---

## Emircan — Günlük kısım + arayüz

**Şu an:** Günlük kısmın tüm görevleri (P0, P1, P2) bitti. Firebase gelince: duyurular ve kriz modu Firestore'a bağlanacak

**Log:**
- 11:16 — Vite + React + TS + Tailwind iskeleti, React Router (`/` ve `/panel`), klasör yapısı, `.env.example` kuruldu
- 11:20 — Capacitor ile Android mobil uygulama altyapısı eklendi, ilk debug APK derlendi
- 11:25 — Mobil ayarlar: konum + kamera izinleri, dikey ekran, çentik/sistem çubuğu güvenli alanı, telefonda canlı yenileme (`npm run android:live`)
- 11:30 — Mobil uygulama Flutter'a geçti (`mobile/`), Android'de telefonda çalıştı
- 11:45 — Tema/tasarım sistemi, yazı boyutu ayarı, alt menü (Ana Sayfa · Asistan · Bildir · Acil), kriz modu kırmızı tema + önizleme anahtarı
- 11:52 — Hava durumu kartı (anlık/saatlik/7 gün, Open-Meteo) + buzlanma/kar/soğuk/rüzgâr uyarı kuralları
- 11:57 — Son depremler kartı (AFAD, Erzincan 200 km + Türkiye M≥4, yakında M≥4 uyarısı)
- 12:00 — Hava kalitesi kartı (Open-Meteo, Türkiye HKİ kategorileri + öneri)
- 12:08 — Yol durumu (hava kuralıyla zincir uyarısı), kesintiler, nöbetçi eczaneler (e-Devlet linki), haberler (Google Haberler RSS)
- 12:14 — Duyuru bandı, namaz vakitleri (Aladhan/Diyanet), etkinlikler ve semt pazarları, asistan araçları (`tools.dart`), 35 test
- 12:18 — Toplu taşıma kartı (hatlar + sonraki seferler), 37 test
- 17:18 — İnternetsiz acil durum ağı (LoRa mesh) mobil entegrasyonu, `mesh/MOBIL_ENTEGRASYON_PROMPT.md`'ye göre (`mobile/lib/features/emergency/`): BLE katmanı + sahte kart, `MeshController` (HELLO, kopunca yeniden bağlanma, sohbet ✓/✓✓, jeton, SOS + Kurtarıldım, kurtarıcı listesi + Aldım, yakınını ara, yetkili girişi/mod/kart kurulumu), Acil sekmesi `EmergencyPage` (yer tutucunun yerine), QR ile kişi ekleme. Kriz modu birleşmesi `main.dart`'ta: kart ya da sunucu ACİL derse kriz. Düzeltmeler: AndroidManifest'e Bluetooth izinleri, tarama eski sonuçları almıyor, yarım bağlantı kartta yer tutmuyor, bozuk QR ipucu `-` sayılıyor, konum izni kontrolü. 21 yeni test (toplam 91). `permission_handler` için `compileSdk = 37` yapıldı; debug APK telefonda (Samsung A24, Android 16) açılıyor. Gerçek kartla henüz denenmedi (kartlar Musa'da).
- 17:40 — Sunucu: `POST /api/safety-checks` + `GET /api/safety-checks/summary` (`server/.../emergency/safety/`, Musa'nın P0 görevi, Musa'ya haber verilmeli). Hem uygulamadan hem LoRa MERKEZ kartından (`X-Device-Id: mesh-<kişi>`) gelen kayıtları alır; kartın ihtiyaç adlarını (SU, ILAC, MAHSUR…) panel kategorilerine (SU_GIDA, ILAC_SAGLIK, ENKAZ…) çevirir, 0,0 konumu "konum yok" sayar. Özet her cihazın son bildirimini sayar, mahalleyi en yakın toplanma alanından bulur, panelin beklediği `safe/needHelp/needs/regions/helpPoints` alanlarını döner; tam konum içerdiği için `X-Admin-Key` ister. Kişiler arası sohbet mesajları sunucuya hiç gelmez (kart iletmez). Uçtan uca HTTP testi (H2), Supabase'de denenmedi.
- 17:55 — Musa'nın kalan kod işleri (Musa'ya haber verilmeli): sunucuda `GET /api/assembly-points?lat=&lng=` (`emergency/assembly/`, mesafeye göre + Google Maps yürüyüş linki). Mobil Acil sekmesine **En yakın toplanma alanı** (harita, mesafe, yol tarifi; internet yoksa telefonda saklanan son liste ya da gömülü liste, konum sunucuya gitmez) ve **Deprem anı rehberi** (internetsiz, acil numaralar). YARDIM İSTE / Güvendeyim artık internet varsa `POST /api/safety-checks`'e de gidiyor, kart yokken bile merkez görüyor; `meshId` ile MERKEZ kartının kaydıyla aynı kişi sayılıyor (çift sayım yok). Asistanın `ASSEMBLY_POINTS` butonu doğrudan haritayı açıyor. 98 mobil test geçti, APK Samsung'a kuruldu. Toplanma alanı koordinatları hâlâ ÖRNEK (seed), doğrulanmalı.

**Diğerlerine hazır olanlar:**
- **YENİ — Konum:** `LocationService.current()` (`app/lib/core/location_service.dart`). İzin ister, olmazsa `null` döner, çökmez. İzzet ve Musa doğrudan kullanabilir.
- **YENİ — Ekran yönlendirme:** `AppNavigator.take({AppScreen.xxx})` ile asistandan gelen isteği alın (bkz. CLAUDE.md → "Asistan aksiyonları"). İzzet: `REPORT_FORM` prefill + `MY_REPORTS`. Emircan: `DAILY` section/itemId. Musa: `EMERGENCY`, `ASSEMBLY_POINTS`.
- **Flutter mobil uygulama (`mobile/`):** `cd mobile && flutter run`. Sekmeler `mobile/lib/app/shell.dart` içindeki `_pages` listesinde; şimdilik geçici sayfalar `mobile/lib/features/placeholders.dart`'ta. Kendi ekranını yazınca oradaki yer tutucuyu değiştir (İzzet: Bildir, Musa: Acil, Temel: Asistan).
- **Temel (asistan):** `mobile/lib/data/tools.dart` → `geminiFunctionDeclarations()` (Gemini `tools` alanı) ve `runCityTool(ad)` (JSON döner, hata fırlatmaz). 11 araç: `getWeather, getAirQuality, getEarthquakes, getOutages, getPharmacies, getRoads, getNews, getEvents, getAnnouncements, getTransit, getPrayerTimes`.
- **Musa (kriz modu):** `AppScope.read(context).setCityMode(CityMode.crisis, message: ...)` → tüm uygulama kırmızı temaya geçer, üstte uyarı bandı çıkar ve Acil sekmesi açılır. Firebase gelince `cityState/current` dinleyicisi bunu çağıracak.
- **Duyurular:** `Announcement.fromMap(id, data)` Firestore `announcements` belgesini okur (createdAt: Timestamp ya da ISO).
- Ortak arayüz parçaları: `mobile/lib/widgets/ui.dart` → `InfoCard`, `StatusChip`, `AlertBox`, `LoadingBlock`, `ErrorBlock`, `SourceLine`; renkler/ölçüler `mobile/lib/app/theme.dart`.

- 18:30 — Engelli modu (Ayarlar): görme (büyük yazı, yüksek kontrast, sesli okuma), işitme (kriz titreşimi + yanıp sönen uyarı), bedensel (büyük butonlar, tek dokunuşla SOS). SOS'a "Engelli birey" ve not otomatik eklenir.
- 18:50 — Bildir ekranı sadeleşti: tür sorusu kalktı, kategoriler ikonlu kutular, yazınca triyaj tahmini, fotoğraf (kamera/galeri), "Bildirimlerim" durum takibi. `CEVRE_DUZENI` mobilde ve panelde ("Çevre Düzeni / Kaldırım İşgali").
- 19:10 — "Ben de yaşıyorum": kategori ve konum belli olunca yakındaki (100 m) açık, başkasına ait aynı ihbar kartta çıkar; tek dokunuşla destek (`POST /api/reports/{id}/support`). Kriz modunda ve kriz / güvenlik / sosyal yardım / diğer kategorilerinde sorulmaz. "İhbarı gönder" her zaman çalışır.

**Engeller / ihtiyaçlar:**
- Firebase kurulumu (ortak görev): duyurular ve kriz modu şimdilik örnek veri / önizleme anahtarıyla çalışıyor.

---

## İzzet — İhbar

**Şu an:**

**Log:**
- 19:00 — Aynı ihbarlar birleşiyor (`ReportClusters.java`): aynı kategori, 50 m, 14 gün → panelde tek iş, `supportCount` = bildiren + destekleyen diğer kişiler. Veritabanında hiçbir ihbar silinmez, herkes kendi ihbarını "Bildirimlerim"de görür, durum hepsinde birlikte değişir. Tehlikeli (4-5) ihbar sıradan ihbara karışmaz; kriz, yardım, güvenlik ve konumsuz ihbarlar birleşmez. Temel: panelde değişiklik gerekmez. Emircan: "Ben de yaşıyorum" butonu için sunucu hazır.
- 18:20 — Kriz modunda sıradan ihbar kendi kategorisinde kalıyor ("yolda çukur var" artık YANGIN olmuyor) ve aciliyeti yükselmiyor. Tehlike olayları eklendi ("teller yerde", "üstüne düştü", "ambulans geçemiyor"...). Yeni 77 mesajlık sınavda tehlike yakalama 26/45 → 45/45, yanlış alarm 14/32 → 2/32 (`triage/data/sinav_oncelik.csv`, mesajlar sentetik). Not: kriz modu artık +1 aciliyet vermiyor, kriz kategorilerinin tabanı zaten 4-5.
- 18:10 — Triyaj yedeği laptoptaki Gemma oldu (`ollama pull gemma4:e2b`, 4,6 GB; ad `TRIAGE_LLM_MODEL` ile değişir). İhbarlarda Gemini ve Qwen kullanılmaz: ölçümde Qwen sonucu kötüleştirdi. 151 mesajda model tek başına 134, Gemma ile 138 doğru. Asistan etkilenmez.
- 17:15 — İhbar uçları yazıldı (`server/.../report/`): kaydetme (fotoğraflı), liste, detay, durum, destek, `classify`. Triyaj zinciri bağlı: Python modeli → LLM → anahtar kelime kuralları. 9 yeni test; H2 demo sunucusu ve gerçek triyaj servisiyle uçtan uca denendi. Supabase ve Gemini ile denenmedi.
- 14 Aralık: Triyaj verisine gerçek şikayet üslubunda 1817 örnek eklendi (kategori başına en az 100), model yeniden eğitildi. eval.csv %96,7, çapraz doğrulama %83,3.
- 15:40 — Triyaja anlam modeli eklendi (kurulum: `python -m model.hibrit`, ~1,1 GB), çapraz doğrulama %90,3. Yeni kategori `CEVRE_DUZENI` (kaldırım işgali, Zabıta): Flutter ve Spring kategori listelerine de eklenmeli.
- 14:30 — Triyaj aciliyet kuralları düzeltildi: ifadeler artık kelime başından aranıyor ("bakımsız" → "akım", "kanalizasyon" → "kan" yanlış eşleşmeleri giderildi), Türkçe karaktersiz yazım da tanınıyor. Testler: `triage/tests/test_rules.py`.

**Diğerlerine hazır olanlar:**
- **İhbar uçları:** `POST /api/reports` (multipart: `data` JSON + isteğe bağlı `photo`), `GET /api/reports?mine=&type=&status=&category=&near=lat,lng&radius=&limit=`, `GET /api/reports/{id}`, `POST /api/reports/{id}/support`, `PATCH /api/reports/{id}/status` (panel), `POST /api/reports/classify` `{text, type?, lat?, lng?}`.
  - Aciliyet ve birimi sunucu belirler, istemciden gelen değer yok sayılır. Kategori gönderilirse kullanıcının seçimi geçerlidir (`classificationSource: USER`).
  - `description` ve `photoUrl` yalnızca panele ve ihbarın sahibine döner (KVKK), diğerlerine `null`.
  - Konumsuz ihbar reddedilmez: şehir merkezine konur, `neighborhood` = "Konum belirtilmedi".
  - Emircan: fotoğraf için multipart'a `photo` dosyası eklemek yeterli (JPEG, PNG, WebP; en fazla 10 MB).
  - Musa: acil ihtiyaç için `type: ACIL` + `category` yeterli, açıklama zorunlu değil.

**Engeller / ihtiyaçlar:**
-

---

## Musa — Acil durum

**Şu an:**

**Log:**
-

**Diğerlerine hazır olanlar:**
-

**Engeller / ihtiyaçlar:**
-

---

## Temel — Web paneli + LLM

**Şu an:** Dijital ikizin dört prototip adımı var; doğruluk/sınırlar için docs/DIJITAL_IKIZ_DOGRULUK.md: A (canlı yol durumu, trafik, mahalle riski), B (deprem senaryosu), C (geçmişi oynatma), D (elle yol işaretleme + asistan aracı `getRoadConditions`). Admin paneli yenilendi. Günaydın brifingi bitti. Sıradaki — panel/sunucu: Supabase bağlantısı → pgvector doğrulama; LLM: `classifyWithLlm` (İzzet'in triyaj zincirinin 2. adımı) → Emircan'ın servisleri gelince asistan araçları + brifing kaynağı → demo provası. Panel, İzzet'in ihbar uçları ve Musa'nın güvenlik bildirimi uçları gelince otomatik canlı veriye geçer.

**Log:**
- 18:58 — Dijital ikiz doğruluk düzeltmeleri: eksik/eski hava UNKNOWN, veritabanı hatasında 503, ihbar ICE_REPORTED ile yetkili işaretinden ayrı; altı saatlik yağış zaman penceresi ve 30 dk hava geçerliliği. Geçmiş görünümde bugünün hava/modu kullanılmıyor, eski ihbar durumu uydurulmuyor. Operasyon önceliği deprem riski değildir; yol kimliğine bağlı trafik oynatması kaldırıldı. Depremde yanlış Bakun–Wentworth atfı ve +1 katsayısı kaldırıldı; model ILLUSTRATIVE_UNVALIDATED olarak etiketlendi. Toplanma/barınma ayrıldı, barınma kapasitesi/açığı null. Önceki 15:12/15:22 kayıtlarındaki doğrulama/kalibrasyon iddiaları bu incelemeyle geçersizdir. Sunucu: 73 başarılı, 4 canlı model testi atlandı; Flutter: 16 test başarılı, analyze temiz, web release derlemesi başarılı. Kurulu Flutter 3.47.5 için iki tema tipi uyumluluğu düzeltildi. Ayrıntı ve sonraki rapor aşaması: docs/DIJITAL_IKIZ_DOGRULUK.md.

- 18:30 — Akıllı operasyonlar eklendi: durak kamera/video/elle sayımı, örnek araç ataması ve 30 dk ek sefer karşılaştırması; yol/ihbar temelli tuzlama öncelikleri; ayrı saha sayımıyla toplanma kapasitesi/alternatif alan önerileri; 30 günlük tekrarlayan ihbar analizi. Panelde dört sekme, açıkça etiketli sunum senaryosu ve mobil sefer simülasyonu kartı var. Yeni API: /api/panel/operations + /api/transit/operations. Kamera aracı: server/tools/vision/counter.py (YOLO + takip + bekleme filtresi; yalnızca sayı gönderir). Onaylar/sayımlar bellekte; filo ve seferler simülasyon. Son test raporları: 65 sunucu testi başarılı, 4 canlı model testi atlandı; 13 Flutter testi, temiz analyze, başarılı web release derlemesi; 3 Python testi ve örnek görüntüde 4 kişilik model/takip kontrolü. Mobil tam APK, kurulu SDK eski olduğu için derlenmedi; yeni kart bağımsız test edildi. Kullanım/sınırlar: docs/AKILLI_OPERASYONLAR.md.

- 16:10 — Model seçici (Gemini / Yerel model): Ollama 0.40.22 laptopa kuruldu, önceki 3B yerel model indirildi. Sunucu: `assistant/llm/ChatModels.java` Gemini ve Ollama'yı aynı anda açık tutar (`AI_CHAT=google-genai` + `OLLAMA_ENABLED=true`). Yeni uç `GET /api/assistant/models` → `{defaultProvider, providers[{id, label, model, local, available, note}]}` (Ollama kapalı / model indirilmemişse `available=false` + neden). `POST /api/assistant/chat(/stream)` isteğine isteğe bağlı `provider` (`gemini` | `ollama`), cevaba `provider` eklendi; eski istemciler bozulmaz. Deneme sırası: Gemini seçiliyse ana → yedek Gemini → (açıksa) yerel model; yerel model seçiliyse yalnızca yerel (KVKK: Gemini'ye düşülmez). Yerel modelde akış süresi 120 sn. Brifing (`LlmText`) de aynı zinciri kullanır. Flutter (`app/`): asistan ekranının üstünde model seçici (seçim hatırlanır), cevabın altında hangi modelin cevapladığı. Sunucu 30 + yeni 4 model seçimi testi, Flutter asistan testleri geçti. Canlı yerel model testi (`AssistantOllamaLiveTest`, `-Dlive=true`) yazıldı ama çalıştırılmadı. Not: 3B modelin Türkçesi zayıf (doğrudan denemede ~15 token/sn, bozuk cümleler); daha iyi Türkçe için `OLLAMA_MODEL=gemma3:4b`. Telefon uygulaması (`mobile/`, Emircan) henüz seçiciyi göstermiyor, sunucunun varsayılanını kullanır.
- 15:50 — Dijital ikiz (D) elle yol işaretleme. **Yeni tablo `road_marks`** (`db/schema.sql`, `CREATE TABLE IF NOT EXISTS`, mevcut tablolara dokunmaz; Supabase'e bir kez uygulanmalı): `id, road_id, road_name, kind (CLOSED/ICE/SNOW), note, created_at, expires_at, cleared_at`. Uçlar (@AdminOnly): `GET/POST /api/panel/twin/road-marks` (`{roadId, kind, note, hours}`; hours 0 = süresiz, boşsa 12, en çok 168) ve `DELETE /api/panel/twin/road-marks/{id}` (silmez, `cleared_at` yazar; geçmişi oynatmada görünür). Belediye işareti otomatik tahminin önüne geçer, gerekçede "Belediye kapattı (saat): not" yazar; kapalı yolun trafiği `CLOSED`. Panel: yol detayında "Elle işaretle" (Kapalı / Buzlu / Karlı, not, süre, "İşareti kaldır"); kapalı yol haritada koyu kırmızı kesikli. Asistan: `getRoadConditions(roadName?)` aracı (kapalı, buzlu/karlı yollar, yoğun trafik, hava, tahmin uyarısı; kişisel veri yok), normal ve kriz istemlerine eklendi. Sunucu 2 yeni test (HTTP işaretleme akışı, yol aracı), panel demo sunucusuyla denendi.
- 15:28 — Dijital ikiz (C) geçmişi oynatma: `GET /api/panel/twin/timeline?hours=` (@AdminOnly; 6 saate kadar 15 dk, 48 saate kadar 1 saat, üstü 3 saatlik dilimler: yeni ihbar, acil ihbar, yardım bekleyen, güvende + acil ihbar işaretleri). `GET /api/panel/twin?at=` artık ihbarın o andaki durumunu da yaklaşık veriyor: durum geçmişi tutulmadığı için `updated_at` o andan sonraysa ihbar o anda "Alındı" sayılır (şema değişmedi). Panel: Canlı modda zaman çubuğu (etkinlik grafiği, kaydırıcı, 6 saat / 24 saat / 3 gün, oynat/duraklat, "Canlı'ya dön"); geçmişteyken otomatik yenileme durur. Hava ve şehir modu geçmişte de güncel değer (notta yazıyor). Sunucu 1 yeni HTTP testi, panel demo sunucusuyla denendi.
- 15:22 — Dijital ikiz (B) deprem senaryosu: `POST /api/panel/twin/simulate` (@AdminOnly, gövde `{preset?, lat?, lng?, magnitude?, depthKm?, localHour?}`), `GET /api/panel/twin/scenarios`. Hazır senaryolar: 1992 Erzincan (Ms 6.8, 19:18), şehrin altında M7.2 gece (varsayımsal), batıda M5.8 gündüz (varsayımsal). Şiddet: Bakun ve Wentworth (1997) + Erzincan havzası için +1 zemin etkisi (1992'de şehirde gözlenen IX ile uyumlu). Mahalle başına ağır / orta hasar payı, enkaz altında kalma riski, yaralı, barınma ihtiyacı; en yakın toplanma alanına yük; enkaz riskli yollar; öncelik listesi (arama kurtarma sırası, çadır alanı açığı, dolan alanlar, kontrol edilecek ana yollar). Hiçbir şey kaydedilmez, bildirim gitmez; ekranda "SENARYO" uyarısı. Panel: dijital ikizde "Canlı / Deprem senaryosu" geçişi, büyüklük / derinlik / saat kaydırıcıları, merkez üssünü haritadan seçme, mahalleye tıklayınca ayrıntı. Sunucu 6 yeni test, panel demo sunucusuyla denendi.
- 15:12 — Dijital ikiz (A): `GET /api/panel/twin?at=` (@AdminOnly) ve `GET /api/map/layers` (herkese açık, kişisel veri yok: açıklama, cihaz ve yardım konumu verilmez). Coğrafi veri OSM'den bir kez üretildi: 241 ana yol parçası, 46 mahalle (`resources/twin/*.geojson`; mahalle sınırları merkez noktalarından Voronoi = **yaklaşık**, nüfus **tahmini**; betikler `server/tools/twin/`). **Yol durumu:** Open-Meteo (zemin sıcaklığı, son 6 saat yağış/kar, nem) → NORMAL / WET / SNOW / ICE_RISK; yola 150 m içinde son 12 saatte KAR_BUZLANMA ihbarı varsa ICE (doğrulanmış). **Trafik:** canlı veri yok, saat profili + yol sınıfı + hava + son 3 saatin TRAFIK ihbarları + kriz modundan **tahmin**. **Mahalle riski:** açık / acil ihbar, yardım bekleyen, buzlu yol, kriz modunda toplanma alanı kapasitesi → 0-100 + gerekçeler. Her renk gerekçesiyle döner. Sunum provası için `app.twin.demo-weather=icy|snow` (cevapta `source: DEMO` yazar). Supabase'siz yerel demo sunucusu: `LocalDemoServer` (H2 + örnek veri, bkz. `server/tools/twin/README.md`). Panel: "Dijital ikiz" sayfası (yol durumu ↔ trafik katmanı, mahalle risk alanları, yola / mahalleye tıklayınca gerekçe). Sunucu 8 yeni test (kurallar, coğrafi veri, HTTP, gizlilik), Flutter analyze temiz, panel demo sunucusuyla Chrome'da denendi.
- 15:01 — Yerel model seçeneği (kod hazır, kurulum yapılmadı): `spring-ai-starter-model-ollama`, `AI_CHAT=ollama` + `OLLAMA_MODEL` (varsayılan önceki 3B yerel model; araç çağırmayı destekleyen model gerekli, Gemma 3 o tarihte araç desteklemiyordu; Gemma 3 için araçsız yerel yol kullanılıyor). Kod sağlayıcıdan bağımsız: aynı araçlar, prompt'lar, akış. Ollama kapalıysa sunucu açılır, asistan yedek cevap verir (test). Gemini yedek model zinciri yalnızca `google-genai`'de kullanılır. pom.xml'e bağımlılık eklendi (ortak dosya). Sunucu 30 test geçti.
- 14:58 — Akışlı sohbet: `POST /api/assistant/chat/stream` (SSE; gövde `/chat` ile aynı). Olaylar: `delta` → `{text}`, `done` → `/chat` cevabının aynısı (son metin, kaynaklar, butonlar). Model cevaba başlamadan hata verirse yedek modele geçilir; cevap yarıda kesilirse eldeki metin notla döner. Gemini araç kullanırken de akış çalışıyor (canlı test: bilgi tabanı + ihbar butonu). Flutter: `features/assistant/sse.dart`, cevap harf harf yazılıyor; akış hiç metin vermeden bozulursa `/chat`'e düşülüyor. `/chat` ucu değişmedi. Sunucu 28, Flutter 9 test geçti.
- 14:37 — Duyurulara fotoğraf: `announcements.image_url` sütunu (schema.sql'de `ALTER TABLE ... ADD COLUMN IF NOT EXISTS`, mevcut kodu bozmaz). `POST /api/announcements/images` (@AdminOnly, multipart `photo`, en fazla 10 MB; tür dosya baytlarından anlaşılır, JPEG/PNG/WebP/GIF) → `{imageUrl}`; `GET /api/announcements/images/{ad}` (herkese açık). Fotoğraflar laptopta `server/uploads/` altında (git'e girmez, `UPLOADS_DIR` ile değişir). `POST /api/announcements` artık isteğe bağlı `imageUrl` alır; sadece bu sunucuya yüklenmiş adres kabul edilir. Panel: fotoğraf ekle / değiştir / kaldır, önizlemede görünür, listede küçük resim, tıklayınca büyür. Sol menü daraltılabilir (sadece simgeler). Sunucu 22, Flutter 5 test geçti (yükleme uçtan uca HTTP testiyle denendi).
- 14:31 — Günaydın brifingi: `GET /api/daily/briefing` → `{greeting, summary, highlights[{kind,text}], mode, source: LLM|RULES, sources[], generatedAt}`. Bilgiler `BriefingFactSource` bean'lerinden toplanır (şimdilik: son 48 saatin duyuruları + açık ihbar özeti), Gemini 2-3 cümle yazar. Önbellek: bilgiler değişmedikçe aynı gün LLM yeniden çağrılmaz; Gemini yoksa kural tabanlı özet (5 dk sonra tekrar denenir); kriz modunda LLM'siz sabit kriz özeti. Ortak `LlmText` bileşeni (araçsız çağrı + yedek model zinciri; classifyWithLlm de bunu kullanacak). Canlı Gemini ile denendi, sunucu 23 test geçti.
- 14:18 — Admin paneli baştan yazıldı (`features/panel/`): koyu kenar çubuğu + 5 sayfa. **Genel bakış:** sayı kutucukları, aciliyet renkli ihbar haritası (OSM), acil kuyruk (4-5, en eski önce), kategori / mahalle / birim dağılımı. **İhbarlar:** arama, durum / kategori / aciliyet filtreleri, sıralama, liste ↔ harita, sağda detay (triyaj kaynağı + güven, konum haritası, İşleme al / Çözüldü / Yeniden aç → `PATCH /api/reports/{id}/status`). **Kriz yönetimi:** hazır mesajlarla kriz modu aç/kapat (onaylı), güvende / yardım bekleyen sayıları, yardım haritası + toplanma alanları, ihtiyaç ve mahalle tablosu. **Duyurular:** seviye seçimi, telefon bildirimi önizlemesi, liste. **Sistem:** sunucu ve veri kaynağı durumu, bilgi tabanı durumu + yeniden yükleme butonu. Veri 15 sn'de bir yenilenir. `GET /api/reports`, `GET /api/safety-checks/summary`, `GET /api/assembly-points` sunucuda henüz yok: panel bu durumda örnek veri gösterir ve üstte "Örnek veri" etiketi çıkar; uçlar gelince kod değişmeden canlı veriye geçer. Flutter analyze temiz, 4 test geçti; panel Chrome'da örnek veriyle denendi (sunucu kapalıyken).
- 13:55 — RAG 4a: `rag-docs/` altında 6 doküman (acil numaralar, AFAD deprem rehberi, ihbar birimleri, uygulama/belediye hizmetleri, Erzincan deprem geçmişi, kış güvenliği), front-matter ile kaynak + tarih. `KnowledgeBase`: her zaman bellek içi anahtar kelime araması (Türkçe karakter/ek toleranslı, BM25); pgvector açıksa arka planda yükleme + SHA-256 ile değişiklik takibi (sadece değişen doküman yeniden embed edilir; `knowledge_docs` tablosu yerine vector_store metadata'sı, şema değişikliği yok). Asistan aracı `searchKnowledge` → cevapta kaynak adı + tarih. Panel uçları: `GET /api/assistant/knowledge`, `POST /api/assistant/knowledge/refresh` (@AdminOnly). Embedding: gemini-embedding-001, 768 boyut. Prompt: buton çağrılmadıysa "aşağıdaki butona basın" denmiyor. Sunucu 18 test geçti.
- 13:33 — Duyurular: `GET /api/announcements?limit=` (herkese açık, en yeni önce), `POST /api/announcements` (`@AdminOnly`, `{title, body, level}`; WARNING/EMERGENCY tüm cihazlara push, push hatası yayını bozmaz). Panel: duyuru formu (seviye seçimi, push onayı) + son duyurular listesi. Model konusu çözüldü: Google `gemini-2.5-flash` isteklerini kendisi `gemini-3.5-flash-lite`'a yönlendiriyor (doğrudan API ile doğrulandı); varsayılan ana model artık `gemini-3.5-flash-lite`, yedek `gemini-3-flash-preview`. Model seçimi `defaultOptions.mutate().model(...)` ile; canlı testte ana/yedek geçişi (429 → yedek) doğrulandı. Sunucu 14, Flutter 4 test geçti.
- 13:17 — Canlı Gemini testi (`AssistantGeminiLiveTest`, `-Dlive=true`, H2 ile, Supabase'siz): 8/8 soru yedeğe düşmeden cevaplandı. Düzeltilenler: anahtarsız sunucu açılmıyordu (embedding project-id hatası + ChatClient.Builder), Gemini 503'te tek soru 6+ dk sürüyordu (retry 2 deneme + yedek model zinciri `app.ai.fallback-models`), model ayarı `spring.ai.google.genai.chat.model`. Rapor: `server/target/live-assistant-report.md`.
- 12:41 — Asistan veritabanı araçları (sadece okuma): `getRecentReports`, `getNearestAssemblyPoints` (kullanıcı konumuna göre mesafe + yol tarifi linki), `getAnnouncements`, `getCityStatus`; cevapta `sources[]` doluyor. Flutter: `core/location_service.dart`, asistan konum gönderiyor. `seed.sql` UTF-8 okuması düzeltildi. Sunucu 10 test geçti.
- 12:36 — Asistan ekran yönlendirme: LLM araçları `suggestScreen`, `prepareReportDraft`, `suggestLink` → `actions[]` (NAVIGATE / OPEN_URL / CALL). Flutter: `core/app_navigator.dart` + kabukta sekme geçişi. Sunucu 6, Flutter 3 test geçti.
- 12:29 — Asistan 1. adım: `POST /api/assistant/chat` (Spring AI ChatClient, normal/kriz prompt'ları, yedek cevap, kriz butonları), Flutter sohbet ekranı (öneriler, kaynak etiketleri, aksiyon butonları, 112 arama). Birim testleri geçti. Gemini anahtarı ve veritabanı olmadığı için uçtan uca test edilmedi.
- 11:47 — Ortak iskelet: `server/` (Spring Boot 4.2, common paketi, city-mode + devices uçları, schema/seed SQL), `app/` (Flutter: core, kabuk, alt menü, kriz teması, panel sayfasında kriz modu butonu), `triage/` (FastAPI + kural tabanlı triyaj + eğitim betiği).

**Diğerlerine hazır olanlar:**
- **YENİ — Harita katmanları (Musa, İzzet, Emircan):** `GET /api/map/layers` → `{at, mode, weather, roads: [{id, name, roadClass, points: [[lat,lng]...], condition: UNKNOWN|NORMAL|WET|SNOW|ICE_RISK|ICE_REPORTED|ICE|CLOSED, conditionReasons[], traffic: UNKNOWN|FREE|MODERATE|HEAVY|JAM|CLOSED, trafficReasons[], mark: {kind, note, expiresAt}|null}], reports: [{id, type, category, urgency, status, lat, lng, createdAt}], assemblyPoints: [...], notes[]}`. Acil durum ve ihbar haritaları buzlu yolları / trafiği buradan çizebilir. Çizgi ve alan çizen harita bileşeni: `features/panel/ui/city_map.dart` (`MapLine`, `MapArea`); ihtiyaç olursa `core/map/`'e taşırız (ortak klasör, önce haber).
- **Emircan:** `RoadService` (Sakaltutan, Kızıldağ, Kemah) şehir dışı yollar; ikiz şehir içi yollar. Çakışmıyor, ama ikisini asistanda birleştirmek isteriz.
- **YENİ — Günaydın brifingi:** `GET /api/daily/briefing` → `{greeting: "Günaydın", summary: "...", highlights: [{kind: ANNOUNCEMENT|REPORTS|WEATHER..., text}], mode, source, sources[], generatedAt}`. Emircan: ana sayfa kartı bunu gösterir. Hava/yol/kesinti servislerin hazır olunca brifinge girmesi için `BriefingFactSource` arayüzünü uygulayan bir `@Component` yeter (örnek: `assistant/briefing/BriefingFactSource.java`), ya da bana haber ver ben bağlarım.
- **YENİ — Duyurular:** `GET /api/announcements?limit=5` → `[{id, title, body, level: INFO|WARNING|EMERGENCY, imageUrl?, createdAt}]` (`imageUrl` boş olabilir; göreli adres, önüne sunucu adresi eklenir: `Announcement.imageSrc`), en yeni önce. Emircan: ana sayfa banner'ı bunu kullanabilir. Spring içinden: `AnnouncementService.latest(limit)`. Flutter modeli: `features/panel/announcements/announcement.dart` (`Announcement.fromJson`).
- Spring: `CityModeService.current()` / `isCrisis()`, `@AdminOnly`, `Headers.DEVICE_ID`, `PushService.broadcast(...)`, `GlobalExceptionHandler`
- Flutter: `ApiClient.instance` (get/post/put/patch/multipart), `CityModeService` (provider), `Report` modeli, `ReportCategories`
- Python: `POST /triage` kural tabanlı çalışıyor; model eğitilince otomatik yüklenir

**Engeller / ihtiyaçlar:**
-

---

## Kararlar ve değişiklikler

Veri sözleşmesi, teknoloji veya kapsamla ilgili ortak kararlar buraya yazılır.

- **Mobil uygulama:** Flutter (Android öncelikli).
- **Web paneli:** Flutter web. Mobil ile aynı proje, giriş noktası `main_panel.dart`.
- **Sunucu:** Spring Boot 4.2 + Java 17. **Bulut sunucu yok:** Spring ve Python triyaj servisi laptopta çalışacak, telefon aynı ağdan (hotspot) bağlanacak. Veritabanı Supabase'de.
- **Veritabanı:** Supabase PostgreSQL + pgvector. İhbar fotoğrafları Supabase Storage'da.
- **Push bildirim:** Kriz modu için Firebase Cloud Messaging (FCM). Firebase yalnızca push için kullanılıyor.
- **LLM:** Gemini, Spring AI üzerinden; function calling (araçlar) ve RAG (pgvector).
  - Sağlayıcı ayardan değiştirilebilir.
  - Yerel model: Ollama + Gemma 3 4B. Native araç çağrısı olmadığı için salt okunur şehir verisi sunucuda toplanıp isteme eklenir. Kullanıcı asistan ekranında Gemini ile yerel model arasında seçim yapar; yerel model seçiliyse veri laptoptan çıkmaz (KVKK).
- **İhbar triyajı:** Kendi modelimiz olacak. Python + FastAPI mikroservisi (`triage/`), sahibi İzzet.
  - Spring bu servisi çağırır.
  - Yedekleme zinciri: model → Gemini → anahtar kelime kuralları.
- **Kimlik:** Hesap yok. Cihaz kimliği (`X-Device-Id`) kullanılacak. Panel `X-Admin-Key` ile korunacak.
- **Emircan'ın mobil uygulaması:** günlük kısım ve arayüz `mobile/` klasöründe ayrı bir Flutter projesi olarak hazır; `app/` ile birleştirilecek.
