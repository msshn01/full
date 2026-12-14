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
| Günlük kısım + arayüz | Emircan | 🔨 Devam ediyor | Android APK altyapısı hazır. Sırada: uygulama kabuğu + tema |
| İhbar | İzzet | ⏳ Başlamadı | |
| Acil durum | Musa | ⏳ Başlamadı | |
| Panel + LLM | Temel | ⏳ Başlamadı | |

Durum işaretleri: ⏳ Başlamadı · 🔨 Devam ediyor · ✅ Bitti · 🚧 Engellendi

---

## Emircan — Günlük kısım + arayüz

**Şu an:** Uygulama kabuğu + tema (her yaştan kullanıcıya uygun, büyük yazı ve butonlar)

**Log:**
- 11:16 — Vite + React + TS + Tailwind iskeleti, React Router (`/` ve `/panel`), klasör yapısı, `.env.example` kuruldu
- 11:20 — Capacitor ile Android mobil uygulama altyapısı eklendi, ilk debug APK derlendi
- 11:25 — Mobil ayarlar: konum + kamera izinleri, dikey ekran, çentik/sistem çubuğu güvenli alanı, telefonda canlı yenileme (`npm run android:live`)

**Diğerlerine hazır olanlar:**
- Proje iskeleti: `npm install` → `npm run dev`. Kısayol: `@/` = `src/` (örnek: `import x from '@/lib/data/weather'`)
- Router: `src/app/router.tsx`. Panel hazır olunca `PanelPlaceholder` yerine kendi sayfanı bağla (Temel)
- Android: `npm run android:sync` (telefona kopyala), `npm run android:open` (Android Studio), `npm run android:apk` (APK üret), `npm run android:live` (USB'deki telefonda canlı yenileme, önce `npm run dev`)
- **İzzet / Musa:** Konum ve kamera izinleri Android'de tanımlı. `navigator.geolocation` ve `<input type="file" accept="image/*" capture>` uygulamada doğrudan çalışır.
- Güvenli alan sınıfları: `pt-safe`, `pb-safe`, `px-safe` (çentik ve alt gezinme çubuğu için, `src/index.css`)

**Engeller / ihtiyaçlar:**
-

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
