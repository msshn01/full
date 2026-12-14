# İLERLEME

Herkes yalnızca **kendi bölümünü** günceller. Bu dosya merge çakışmalarını azaltmak için bölümlere ayrılmıştır.

**Ne zaman güncellenir:** Her görev bittiğinde ya da yaklaşık saatte bir.

**Log satırı formatı:** `HH:MM — ne yapıldı / ne yapılıyor`

**"Diğerlerine hazır olanlar":** Başkalarının kullanabileceği hazır parçalar buraya yazılır. Fonksiyon, bileşen ve koleksiyon adlarını belirt.

---

## Genel durum

| Alan | Kişi | Durum | Not |
|---|---|---|---|
| Ortak kurulum | Herkes | 🔨 Devam ediyor | İskelet + klasörler + .env.example hazır (`emir`). Kalan: Firebase, `shared/types.ts`, `CityModeContext`, seed |
| Günlük kısım + arayüz | Emircan | ✅ Bitti | Flutter uygulaması (`mobile/`): kabuk, tema, 11 ana sayfa kartı, 11 asistan aracı. Firebase gelince: duyurular + kriz modu bağlantısı |
| İhbar | İzzet | ⏳ Başlamadı | |
| Acil durum | Musa | ⏳ Başlamadı | |
| Panel + LLM | Temel | ⏳ Başlamadı | |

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

**Diğerlerine hazır olanlar:**
- Proje iskeleti: `npm install` → `npm run dev`. Kısayol: `@/` = `src/` (örnek: `import x from '@/lib/data/weather'`)
- Router: `src/app/router.tsx`. Panel hazır olunca `PanelPlaceholder` yerine kendi sayfanı bağla (Temel)
- Android: `npm run android:sync` (telefona kopyala), `npm run android:open` (Android Studio), `npm run android:apk` (APK üret), `npm run android:live` (USB'deki telefonda canlı yenileme, önce `npm run dev`)
- **İzzet / Musa:** Konum ve kamera izinleri Android'de tanımlı. `navigator.geolocation` ve `<input type="file" accept="image/*" capture>` uygulamada doğrudan çalışır.
- Güvenli alan sınıfları: `pt-safe`, `pb-safe`, `px-safe` (çentik ve alt gezinme çubuğu için, `src/index.css`)
- **Flutter mobil uygulama (`mobile/`):** `cd mobile && flutter run`. Sekmeler `mobile/lib/app/shell.dart` içindeki `_pages` listesinde; şimdilik geçici sayfalar `mobile/lib/features/placeholders.dart`'ta. Kendi ekranını yazınca oradaki yer tutucuyu değiştir (İzzet: Bildir, Musa: Acil, Temel: Asistan).
- **Temel (asistan):** `mobile/lib/data/tools.dart` → `geminiFunctionDeclarations()` (Gemini `tools` alanı) ve `runCityTool(ad)` (JSON döner, hata fırlatmaz). 11 araç: `getWeather, getAirQuality, getEarthquakes, getOutages, getPharmacies, getRoads, getNews, getEvents, getAnnouncements, getTransit, getPrayerTimes`.
- **Musa (kriz modu):** `AppScope.read(context).setCityMode(CityMode.crisis, message: ...)` → tüm uygulama kırmızı temaya geçer, üstte uyarı bandı çıkar ve Acil sekmesi açılır. Firebase gelince `cityState/current` dinleyicisi bunu çağıracak.
- **Duyurular:** `Announcement.fromMap(id, data)` Firestore `announcements` belgesini okur (createdAt: Timestamp ya da ISO).
- Ortak arayüz parçaları: `mobile/lib/widgets/ui.dart` → `InfoCard`, `StatusChip`, `AlertBox`, `LoadingBlock`, `ErrorBlock`, `SourceLine`; renkler/ölçüler `mobile/lib/app/theme.dart`.

**Engeller / ihtiyaçlar:**
- Firebase kurulumu (ortak görev): duyurular ve kriz modu şimdilik örnek veri / önizleme anahtarıyla çalışıyor.

---

## İzzet — İhbar

**Şu an:**

**Log:**
-

**Diğerlerine hazır olanlar:**
-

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

**Şu an:**

**Log:**
-

**Diğerlerine hazır olanlar:**
-

**Engeller / ihtiyaçlar:**
-

---

## Kararlar ve değişiklikler

Veri sözleşmesi, teknoloji veya kapsamla ilgili ortak kararlar buraya yazılır.

- Teknoloji: React + Vite + TS + Tailwind, Firebase, Gemini, Leaflet
- Mobil: Vatandaş uygulaması Capacitor ile Android uygulaması (APK) olarak paketlenir. Aynı React kodu, ayrı mobil kod yok. Kamera/konum gerekirse Capacitor eklentileri kullanılabilir.
- Router: React Router 8 (`createBrowserRouter`, `src/app/router.tsx`)
- **Mobil (14 Aralık güncellemesi, Emircan):** Vatandaş mobil uygulaması **Flutter** ile `mobile/` klasöründe yazılıyor. Capacitor paketi (`android/`) duruyor ama vatandaş uygulaması için kullanılmıyor. Mobil uygulama ekiple Firestore veri sözleşmesi üzerinden konuşur; `CLAUDE.md` henüz güncellenmedi.
