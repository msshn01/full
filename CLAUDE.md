# CLAUDE.md — ŞehirAsistan (çalışma adı)

Bu dosya, projede çalışan herkesin (ve herkesin Claude'unun) ortak referansıdır.
**Her oturumun başında şu üç dosyayı oku:** `CLAUDE.md`, `GOREVLER.md`, `ILERLEME.md`.

## ⛔ EN ÖNEMLİ KURAL: 14 Aralık 2026 saat 22:00'den sonra commit ve push YOK

- **14 Aralık 2026, 22:00 (Türkiye saati, UTC+3)** itibarıyla bu repoya **hiçbir commit ve hiçbir push yapılmaz.** Bu kuralın istisnası yoktur.
- **Hem `main` hem kişisel branch'ler için geçerlidir.** Merge, rebase, amend, force-push, tag ve GitHub web arayüzünden yapılan düzenlemeler de buna dahildir.
- **Gerekçe:** Hackathon kuralı. Jüri 22:00'deki son sürümü baz alır. Sonradan yapılan bir push, projenin diskalifiye edilmesine yol açabilir.
- **Claude için:**
  - Her `git commit`, `git push` veya `git merge` komutundan önce saati kontrol et (`Get-Date` / `date`).
  - Saat 22:00 veya sonrasıysa komutu **çalıştırma**. Kullanıcı ısrar etse bile reddet ve bu kuralı hatırlat.
- **Takvim:**
  - Saat 21:30'da tüm branch'ler `main`'e merge edilmiş olmalı.
  - Saat 21:45'te `main` son kez test edilir.
  - Saat 22:00'de klavyeler bırakılır.

## Repo ve branch'ler

- **Repo:** https://github.com/bonanza-soft/full.git
- **Kişisel branch'ler:** Herkes yalnızca kendi branch'inde çalışır. `main`'e doğrudan commit atılmaz.

  | Branch | Kişi |
  |---|---|
  | `emir` | Emircan |
  | `izzet` | İzzet |
  | `musa` | Musa |
  | `temel` | Temel |

- **`main`:** Ortak kurulum ilk iş olarak `main`'e girer. Ortak kurulum şunlardan oluşur:
  - Flutter ve Spring iskeletleri
  - `core/` ve `common/` paketleri
  - Veritabanı şeması

  Herkes kendi branch'ini `main`'den açar.
- **Kendi branch'ini güncel tut:** Düzenli olarak `git pull origin main` ile çek. Çakışmayı kendi branch'inde çöz.
- **Merge:** Çalışan ve bozuk olmayan özellikler `main`'e Pull Request ile merge edilir. Gün içinde sık merge et, en sona bırakma.
- **Push:** Kendi branch'ine sık push et. Hem yedek olur hem commit geçmişi düzenli görünür.

## Proje

Hackathon'26 (GDG on Campus EBYÜ) — Tema: **Akıllı şehir, hayatı kolaylaştıran sistem.**

Erzincan için tek bir şehir uygulaması. Uygulamanın dört parçası var:

1. **Günlük kısım:** hava durumu, hava kalitesi, yol durumu, kesintiler, nöbetçi eczaneler, haberler, etkinlikler, son depremler.
2. **LLM asistan:** uygulamanın canlı verisini (araçlar) ve kurumsal dokümanları (RAG) kullanarak şehirle ilgili soruları yanıtlar.
3. **İhbar kısmı:** ihbar, arıza, tamir ve yardım talepleri. Fotoğraflar yapay zekâyla sınıflandırılır, aciliyet puanı verilir.
4. **Acil durum kısmı:** kriz modu açılınca (örneğin deprem) uygulamanın tamamı kriz uygulamasına dönüşür.

Belediye ve AFAD tarafı için ayrıca bir **web paneli** var: bildirimler, harita, kriz modunu açma/kapama ve duyuru yayınlama.

**Ana mesaj:** "Her gün kullandığınız şehir uygulaması, deprem anında hayat kurtaran uygulamaya dönüşür. Kriz anında kimse yeni uygulama indirmez."

## Teknoloji

| Katman | Teknoloji |
|---|---|
| Mobil uygulama (vatandaş) | **Flutter** (Android öncelikli) |
| Web paneli (belediye/AFAD) | **Flutter web**: aynı Flutter projesi, ayrı giriş noktası (`main_panel.dart`) |
| Sunucu | **Spring Boot 4.2 + Java 17** (REST API) |
| Veritabanı | **Supabase PostgreSQL** (ücretsiz), RAG için **pgvector** eklentisi |
| Dosya (ihbar fotoğrafları) | **Supabase Storage** |
| Push bildirim (kriz modu) | **Firebase Cloud Messaging (FCM)**: sadece push için |
| LLM | **Google Gemini** (Flash), **Spring AI** üzerinden: function calling (araçlar) + RAG |
| İhbar triyaj modeli | **Python + FastAPI** mikroservisi (`triage/`): kendi modelimiz. Kategori, aciliyet ve birim tahmini yapar. Spring bu servisi HTTP ile çağırır. |
| Harita | `flutter_map` + OpenStreetMap (API anahtarı gerekmez) |
| Dış veri | Open-Meteo (hava + hava kalitesi, anahtarsız), AFAD/Kandilli (deprem), RSS (haber). Kaynak bulunamayan veriler için seed verisi. |
| Çalıştırma ortamı | **Bulut sunucu yok, her şey yerelde (laptop).** Spring (8080) ve Python triyaj (8000) laptopta çalışır, panel laptopta Chrome'da açılır. Telefon, laptopla **aynı ağa** bağlanır (telefonun hotspot'u önerilir, salon Wi-Fi'ı cihazları birbirinden izole edebilir) ve `API_BASE_URL=http://<laptop-IP>:8080` kullanır. Veritabanı Supabase'de (bulutta) durur, ekip aynı veritabanını kullanır. |

## Klasör yapısı

```
app/                                  # Flutter projesi (mobil + web panel)
  lib/
    main.dart                         # Vatandaş uygulaması giriş noktası
    main_panel.dart                   # Web paneli giriş noktası (Temel)
    app/                              # Kabuk, alt menü, tema, router (Emircan)
    core/                             # ORTAK: API istemcisi, modeller, CityMode servisi, cihaz kimliği
    features/
      daily/                          # Günlük kısım (Emircan)
      report/                         # İhbar (İzzet)
      emergency/                      # Acil durum / kriz modu (Musa)
      assistant/                      # LLM asistan ekranı (Temel)
      panel/                          # Web paneli ekranları (Temel)
server/                               # Spring Boot projesi
  src/main/java/com/bonanzasoft/sehir/
    common/                           # ORTAK: config, CityMode, hata yönetimi, DTO'lar, FCM servisi
    daily/                            # Günlük veri servisleri + endpoint'ler (Emircan)
    report/                           # İhbar servisleri + endpoint'ler (İzzet)
    emergency/                        # Acil durum servisleri + endpoint'ler (Musa)
    assistant/                        # LLM: sohbet, araçlar (tools), RAG (Temel)
    panel/                            # Panel'e özel endpoint'ler (Temel)
  src/main/resources/
    application.yml
    db/                               # Şema + seed SQL (mahalleler, toplanma alanları, örnek ihbarlar)
    rag-docs/                         # RAG dokümanları (AFAD rehberleri, belediye hizmetleri, acil numaralar)
triage/                               # Python triyaj servisi (İzzet)
  app/main.py                         # FastAPI: POST /triage, GET /health
  model/                              # Eğitim betiği + kaydedilmiş model dosyası
  data/                               # Eğitim verisi (kaynağı README'de belirtilir)
  requirements.txt
docs/                                 # Sunum, mimari diyagram
```

**Kural:**
- Herkes kendi `features/<alan>` ve `server/.../<alan>` klasörlerinde çalışır.
- Ortak klasörlere (`app/lib/core/`, `server/.../common/`, `db/` şeması, `CLAUDE.md`) dokunmadan önce ekibe haber verilir.

## Ekip ve sorumluluk alanları

Herkes kendi özelliğini **uçtan uca** yapar: Flutter ekranı + Spring endpoint'i + tablo.

| Kişi | Alan | Flutter | Spring |
|---|---|---|---|
| Emircan | Günlük kısım + uygulama arayüzü (kabuk, alt menü, tema) | `app/lib/app/`, `app/lib/features/daily/` | `server/.../daily/` |
| İzzet | İhbar + triyaj modeli | `app/lib/features/report/` | `server/.../report/` + `triage/` (Python) |
| Musa | Acil durum / kriz modu | `app/lib/features/emergency/` | `server/.../emergency/` |
| Temel | Web paneli + LLM asistan | `app/lib/main_panel.dart`, `app/lib/features/assistant/`, `app/lib/features/panel/` | `server/.../assistant/`, `server/.../panel/` |

## API sözleşmesi (REST)

Ekip birbirine yalnızca bu uçlar ve tablolar üzerinden bağlıdır. **Bunları değiştirmeden önce herkese haber ver.**

**Genel kurallar:**
- Tüm uçlar `/api` altındadır. JSON alan adları camelCase, tarihler ISO-8601 formatındadır.
- **Kimlik:** Hackathon için hesap yok. Mobil uygulama ilk açılışta bir UUID üretir ve her istekte `X-Device-Id` başlığıyla gönderir.
- **Panel uçları:** `X-Admin-Key` başlığı ister. Değeri ortam değişkeninden okunur.

| Uç | Açıklama | Sahibi |
|---|---|---|
| `GET /api/city-mode` | `{ mode: "NORMAL" \| "CRISIS", message, updatedAt }` | ortak |
| `PUT /api/city-mode` | Kriz modunu aç/kapat (panel). Tüm cihazlara FCM push gönderir. | Temel |
| `POST /api/devices` | FCM token kaydı: `{ deviceId, fcmToken }` | ortak |
| `GET /api/daily/weather` · `/air-quality` · `/earthquakes` · `/outages` · `/pharmacies` · `/roads` · `/news` · `/events` | Günlük veriler | Emircan |
| `GET /api/daily/briefing` | LLM ile üretilen "Günaydın" özeti | Temel |
| `POST /api/reports` | Yeni ihbar (multipart: `photo` + `data` JSON) | İzzet |
| `GET /api/reports?mine=true&type=&status=&near=lat,lng` | İhbar listesi | İzzet |
| `GET /api/reports/{id}` · `POST /api/reports/{id}/support` | Detay / "ben de yaşıyorum" desteği | İzzet |
| `PATCH /api/reports/{id}/status` | Durum güncelleme (panel) | İzzet |
| `POST /api/reports/classify` | Metin (+ fotoğraf) → `{ category, urgency, department, confidence, source }`. Önce Python triyaj servisi, gerekirse yedekler (bkz. "İhbar triyajı"). | İzzet |
| `POST /api/safety-checks` | `{ status: "SAFE" \| "NEED_HELP", lat, lng, needs[] }` | Musa |
| `GET /api/safety-checks/summary` | Bölge bazlı güvende / yardım bekleyen sayıları | Musa |
| `GET /api/assembly-points?lat=&lng=` | En yakın toplanma alanları (mesafeye göre) | Musa |
| `GET /api/announcements` · `POST /api/announcements` | Duyurular (POST: panel) | Temel |
| `POST /api/assistant/chat` | `{ messages: [{role, content}], lat, lng, provider? }` → `{ reply, sources[], actions[], provider }`. `provider`: `gemini` \| `ollama` (boşsa sunucunun varsayılanı) | Temel |
| `GET /api/assistant/models` | Seçilebilir modeller: `{ defaultProvider, providers: [{id, label, model, local, available, note}] }` | Temel |

### Asistan aksiyonları (ekranlara yönlendirme)

Asistan cevabındaki `actions[]` butonlara dönüşür. `{ type, label, payload }`:

| type | payload | Ne yapar |
|---|---|---|
| `NAVIGATE` | `screen` + isteğe bağlı `section`, `itemId`, `prefill` | Uygulamada ilgili ekrana gider |
| `CALL` | `number` | Telefonda aramayı açar (ör. 112) |
| `OPEN_URL` | `url` (https) | Haberin/duyurunun web sayfasını açar |

**`screen` değerleri ve sahipleri:**
- `DAILY` (Emircan): `section` ile kart seçilir: `weather`, `air_quality`, `earthquakes`, `outages`, `pharmacies`, `roads`, `news`, `events`, `announcements`. `itemId` varsa ilgili haber/duyuru açılır.
- `REPORT_FORM` (İzzet): `prefill = { type, category, description }` ile form önceden dolu açılır. Asistan ihbarı **göndermez**, kullanıcı kontrol edip gönderir.
- `MY_REPORTS` (İzzet): kullanıcının ihbarları.
- `EMERGENCY`, `ASSEMBLY_POINTS` (Musa): acil durum ekranı, en yakın toplanma alanları.

**Flutter'da nasıl çalışır:** `core/app_navigator.dart`. Asistan butonu `AppNavigator.go(...)` çağırır, kabuk ilgili sekmeye geçer. Hedef ekran isteği kendisi alır:
```dart
final req = context.read<AppNavigator>().take({AppScreen.reportForm});
if (req != null) { /* req.prefill / req.section / req.itemId ile ekranı ayarla */ }
```
Ekranını yönlendirmeye hazır hale getirmek her ekran sahibinin işidir (Emircan: bölüme kaydırma, İzzet: formu doldurma, Musa: toplanma alanı haritası).

**Kriz modu nasıl yayılır:**
1. Uygulama açıkken `GET /api/city-mode` adresini 5 saniyede bir yoklar (polling).
2. Uygulama kapalı ya da arka plandayken FCM push gelir.

İkisi birlikte kullanılır, böylece Wi-Fi'da bir sorun olsa bile demo çalışır.

## Veritabanı (PostgreSQL)

| Tablo | Kolonlar |
|---|---|
| `city_state` | `id`, `mode`, `message`, `updated_at` |
| `reports` | `id`, `type` (IHBAR / ARIZA / YARDIM / ACIL), `category`, `description`, `photo_url`, `lat`, `lng`, `neighborhood`, `urgency` (1-5), `department`, `status` (RECEIVED / IN_PROGRESS / RESOLVED), `support_count`, `device_id`, `created_at`, `updated_at` |
| `safety_checks` | `id`, `device_id`, `status`, `lat`, `lng`, `needs` (text[]), `created_at` |
| `assembly_points` | `id`, `name`, `neighborhood`, `lat`, `lng`, `capacity` |
| `announcements` | `id`, `title`, `body`, `level` (INFO / WARNING / EMERGENCY), `created_at` |
| `devices` | `device_id`, `fcm_token`, `updated_at` |
| `vector_store` | RAG için Spring AI (pgvector) tarafından yönetilir |

**Notlar:**
- Şema ve seed verisi `server/src/main/resources/db/` altında tutulur.
- Seed verisi Erzincan'ın gerçek mahallelerini ve toplanma alanlarını kullanır. Koordinatlar doğrulanmalı.

## İhbar triyajı (Python servisi)

**Akış:** Mobil uygulama → Spring `POST /api/reports/classify` → Python `POST {TRIAGE_URL}/triage`.

**Python sözleşmesi:**

```
POST /triage
istek: { "text": "...", "imageUrl": "...?", "lat": 39.75, "lng": 39.49, "mode": "NORMAL" | "CRISIS", "emergency": false }
cevap: { "category": "...", "urgency": 1-5, "department": "...", "confidence": 0.0-1.0, "reasons": ["..."], "source": "MODEL" | "LLM" | "RULES", "reviewRequired": false }

GET /health → { "status": "ok" }
```

**Kategoriler** (sabit liste, Flutter, Spring ve Python aynı değerleri kullanır):
- **Normal mod:** `ALTYAPI_YOL`, `AYDINLATMA`, `SU_KANALIZASYON`, `COP_CEVRE`, `TRAFIK`, `PARK_BAHCE`, `GURULTU`, `GUVENLIK`, `KAR_BUZLANMA`, `SOSYAL_YARDIM`, `DIGER`
- **Kriz modu:** `ENKAZ`, `YARALI`, `SU_GIDA`, `BARINMA`, `ILAC_SAGLIK`, `YANGIN`, `GAZ_KACAGI`

**Aciliyet (1-5):**
- Model tahmini + kural tabanlı ayar.
- Örnek kurallar: "çocuk", "yaşlı", "kan", "gaz kokusu", "mahsur" gibi kelimeler aciliyeti yükseltir. Kriz modunda taban aciliyet yükselir.
- `reasons[]` alanında neden bu puanın verildiği yazılır. Jüriye açıklanabilirlik gösterilir.

**Yedekleme zinciri** (Spring tarafında; demo çökmez):
0. Kriz modu, `emergency: true` veya tehlike ifadesi: Python servisi yerel Gemma 3 4B ile sınıflandırır. Bu yol `source: "LLM"`, kalibre edilmemiş `confidence: 0` döner; Spring bunu düşük güvenli klasik model tahmini sanmamalı. Ollama yoksa Python kurallara döner ve `reviewRequired: true` yapar.
1. Python modeli çalışıyorsa ve `confidence` ≥ 0.6 ise onun sonucu kullanılır. `source: "MODEL"`
2. Python servisi kapalıysa ya da güven düşükse Gemini sınıflandırması kullanılır. `source: "LLM"`
3. O da olmazsa anahtar kelime kuralları devreye girer. `source: "RULES"`

**Sunum mesajı:** Triyaj **kendi modelimiz**. Hızlı çalışıyor, maliyeti yok ve veri dışarı çıkmıyor (KVKK). LLM sadece yedek olarak kullanılıyor.

**Eğitim verisi:**
- Kullanılan veri kaynağı README'de açıkça yazılır.
- Sentetik veri (örneğin LLM ile üretilmiş örnek ihbarlar) kullanıldıysa bu da belirtilir. Bu bir hackathon kuralı.

## LLM asistan tasarımı

- **Sağlayıcı değiştirilebilir:** `application.yml` içinde `app.ai.provider: gemini` var.
  - **Yerel asistan modeli (Ollama, `gemma3:4b`) eklendi.** Kullanıcı asistan ekranından **Gemini** ya da **Yerel model** seçer. **KVKK** gerekçesiyle veri dışarı çıkmasın istenirse yerel model kullanılır. Acil triyaj da aynı modeli kullanır.
  - İkisini birden açmak için: `AI_CHAT=google-genai` + `OLLAMA_ENABLED=true` (önce `ollama pull gemma3:4b`).
  - Gemma 3'ün Ollama sürümü native araç çağrısı kabul etmediğinden yerel asistan ilgili salt okunur şehir verisini önce sunucudan alır ve isteme ekler; Gemini araçları kullanmaya devam eder.
  - Gemini seçiliyse ve hata verirse sırayla yedek Gemini modeli, sonra yerel model denenir. Yerel model seçiliyse Gemini'ye **hiç** geçilmez.
  - Kodda sağlayıcıya özel bağımlılık olmaz. Spring AI'ın `ChatClient` soyutlaması kullanılır.
- **Araçlar (function calling):** Diğer alanların Spring servis metotları `@Tool` olarak sarılır.
  - `getWeather`, `getAirQuality`, `getEarthquakes`, `getOutages`, `getPharmacies`, `getRoads`, `getEvents` (Emircan'ın servisleri)
  - `getReports`, `createReportDraft` (İzzet'in servisleri)
  - `getNearestAssemblyPoint` (Musa'nın servisi)
  - `getCityMode`
- **Diğerlerinden beklenen:** Bu servis metotları saf olmalı, sade DTO döndürmeli ve HTTP'ye bağımlı olmamalı.
- **RAG:** `rag-docs/` altındaki sabit dokümanlar (AFAD rehberleri, belediye hizmetleri, ihbar birimleri, acil numaralar) başlangıçta parçalara bölünür ve pgvector'e yüklenir. Canlı veri RAG'e **konmaz**, araçlarla alınır.
- **Kaynak gösterme:** Asistan şehir bilgilerini yalnızca araç veya RAG sonucuna dayanarak verir ve cevapta kaynağı belirtir. Bilmiyorsa "bilmiyorum" der.
- **Kriz modu:** System prompt değişir. Asistan kısa, sakin, adım adım konuşan bir kriz rehberi olur ve önce en yakın toplanma alanını verir.
- **Yedek cevap:** Gemini hata verirse ya da kota aşılırsa:
  - Normal modda: kibar bir hata mesajı + ilgili veri.
  - Kriz modunda: **sabit, önceden yazılmış güvenlik rehberi** döner. Kriz anında asistan asla boş dönmemeli.

## Ortam değişkenleri ve gizli bilgiler

**Repo public! Hiçbir anahtar commit edilmez.**

**Sunucu** (`server/.env` veya ortam değişkeni):
- `GEMINI_API_KEY`
- `DB_URL`, `DB_USER`, `DB_PASSWORD` (Supabase)
- `SUPABASE_URL`, `SUPABASE_SERVICE_KEY` (Storage)
- `FCM_CREDENTIALS_PATH`: Firebase servis hesabı JSON dosyasının yolu. **Bu JSON asla repoya girmez.**
- `ADMIN_KEY`
- `TRIAGE_URL`: Python triyaj servisinin adresi (örn. `http://localhost:8000`)
- `AI_CHAT`, `AI_EMBEDDING`, `AI_VECTORSTORE`: Yapay zekâ varsayılan olarak **kapalı** (`none`), böylece sunucu Gemini anahtarı olmadan da açılır. Açmak için: `google-genai`, `google-genai`, `pgvector`.

**Örnek dosya:** `server/.env.example` → `server/.env` olarak kopyalanır. Spring bu dosyayı otomatik okur (`spring.config.import`).

**Gitignore:** `.gitignore` içinde şunlar olmalı:
- `.env`
- `application-local.yml`
- `*-firebase-adminsdk-*.json`
- `google-services.json`
- `triage/.venv/`

**Flutter:** API adresi kod içine yazılmaz. `--dart-define=API_BASE_URL=...` ile verilir.

## Çalıştırma

```powershell
# Sunucu
cd server; .\mvnw spring-boot:run

# Triyaj servisi (Python)
cd triage; python -m venv .venv; .venv\Scripts\activate; pip install -r requirements.txt; uvicorn app.main:app --port 8000

# Mobil uygulama (emülatör / telefon)
cd app; flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080

# Web paneli
cd app; flutter run -d chrome -t lib/main_panel.dart --dart-define=API_BASE_URL=http://localhost:8080
```

**Notlar:**
- `10.0.2.2` Android emülatöründen bilgisayara erişim adresidir. Gerçek telefonda laptopun yerel IP'si kullanılır (`ipconfig` → IPv4).
- Telefon laptopa bağlanamıyorsa Windows Güvenlik Duvarı'nda 8080 ve 8000 portlarına izin verilir.
- Sunucu sürekli açık olmadığı için zamanlanmış görevler (örn. RAG güncellemesi) **açılışta** ve sunucu açıkken çalışır; panelde ayrıca elle tetikleme butonu olur.

## Çalışma kuralları (hackathon kuralları dahil)

- **Commit:** Sık ve küçük commit at. Tek seferde dev bir commit atan takım diskalifiye olabilir.
  - Mesaj formatı: `[alan] kısa açıklama`. Örnek: `[report] fotoğraf yükleme eklendi`.
- **Teslim:** 22:00'den sonra commit ve push kesinlikle yok (bkz. en üstteki kural).
- **Branch:** Herkes kendi branch'inde çalışır. Ayrıntılar "Repo ve branch'ler" bölümünde.
- **Kaynak bildirimi:** Kullanılan her dış kaynak (API, kütüphane, hazır kod, yapay zekâ aracı — Claude dahil) README'deki "Kullanılan Kaynaklar" bölümüne eklenir. Bu bir hackathon kuralıdır.
- **Dil:** Arayüz metinleri Türkçe. Kod (sınıf, değişken ve fonksiyon adları) İngilizce.
- **Demo hiçbir koşulda çökmemeli:**
  - Dış API veya Gemini hata verirse seed verisi ya da kural tabanlı bir yedek devreye girer.
  - Yükleme ve hata durumları her ekranda ele alınır.
- **Kendini anla:** Jüri soru soracak. Herkes kendi kısmının nasıl çalıştığını anlatabilmeli.

## Claude için talimatlar

- Oturum başında `GOREVLER.md` dosyasındaki kendi bölümünü ve `ILERLEME.md` dosyasını oku.
- Sadece oturumu açan kişinin sorumluluk alanındaki klasörlerde değişiklik yap. Ortak dosyalara dokunman gerekiyorsa önce sor.
- API sözleşmesine ve veritabanı şemasına uy. Değiştirmek gerekiyorsa değişikliği öner, kendi başına uygulama.
- Bir görev bittiğinde:
  - `ILERLEME.md` dosyasında ilgili kişinin bölümünü güncelle.
  - `GOREVLER.md` dosyasındaki kutucuğu işaretle (`[x]`).
- Gizli anahtarları asla koda veya commit'e yazma.
