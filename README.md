# ŞehirAsistan (çalışma adı)

> Hackathon'26 — GDG on Campus EBYÜ · Tema: Akıllı şehir

**Her gün kullandığınız şehir uygulaması, deprem anında hayat kurtaran uygulamaya dönüşür.**

## Ekip

| İsim | Sorumluluk |
|---|---|
| Emircan | Günlük kısım + uygulama arayüzü |
| İzzet | İhbar + triyaj modeli |
| Musa | Acil durum / kriz modu |
| Temel | Web paneli + LLM asistan |

## Problem

_TODO: Erzincan'da vatandaşın günlük şehir bilgisine ve belediyeye ulaşması dağınık. Kriz anında (deprem) ise kimse yeni uygulama indirmez._

## Çözüm

_TODO: tek uygulama — günlük kısım, LLM şehir asistanı, ihbar (kendi triyaj modelimiz), kriz modu + belediye/AFAD paneli._

## Mimari

```
Flutter mobil (vatandaş) ─┐
                          ├──► Spring Boot API ──► Supabase PostgreSQL (+ pgvector)
Flutter web (panel) ──────┘        │
                                   ├──► Python triyaj servisi (FastAPI, kendi modelimiz)
                                   ├──► Gemini (asistan + yedek sınıflandırma, Spring AI)
                                   ├──► Open-Meteo, AFAD (dış veriler)
                                   └──► FCM (kriz modu push)
```

## Teknolojiler

- **Mobil + panel:** Flutter (Android + web)
- **Sunucu:** Spring Boot 4, Java 17, Spring AI
- **Veri:** Supabase PostgreSQL + pgvector, Supabase Storage
- **Yapay zekâ:** Google Gemini; Python (FastAPI, scikit-learn) triyaj modeli
- **Harita:** flutter_map + OpenStreetMap

## Kurulum

Gereksinimler: JDK 17+, Flutter 3.27+, Python 3.11+.

```powershell
# 1) Sunucu: server/.env.example dosyasını server/.env olarak kopyala ve doldur
cd server; .\mvnw spring-boot:run

# 2) Triyaj servisi
cd triage; python -m venv .venv; .venv\Scripts\activate; pip install -r requirements.txt; uvicorn app.main:app --port 8000

# 3) Mobil uygulama (Android emülatör)
cd app; flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080

# 4) Web paneli
cd app; flutter run -d chrome -t lib/main_panel.dart --dart-define=API_BASE_URL=http://localhost:8080 --dart-define=ADMIN_KEY=dev-admin-key
```

## Emircan'ın mobil uygulaması (Flutter) — `mobile/`

Günlük kısım ve uygulama arayüzü bu klasörde hazırlandı.

**Sunucuya bağlanma:** Uygulama Spring sunucusundan kriz modunu (5 saniyede bir), duyuruları, "Günün özeti"ni ve asistan cevaplarını alır. Sunucuya ulaşamazsa yerel/örnek veriyle çalışmaya devam eder.
- Telefon laptopla aynı ağdaysa: Uygulama → Ayarlar → **Sunucu Bağlantısı** → laptopun IP'si (`ipconfig` → IPv4), örnek `192.168.43.10:8080` → "Kaydet ve bağlantıyı dene".
- Ya da derlerken: `flutter run --dart-define=API_BASE_URL=http://<laptop-IP>:8080`
- Telefon USB ile bağlıysa ağ gerekmez: `adb reverse tcp:8080 tcp:8080` (varsayılan adres `http://127.0.0.1:8080`).
- Asistanın yapay zekâ ile cevap vermesi için `server/.env` içinde `GEMINI_API_KEY` ve `AI_CHAT=google-genai` olmalı (`.env` repoya girmez).
- Uygulama açılışta konum izni ister. Konum asistana (en yakın toplanma alanı, eczane) ve ihbar formuna eklenir; izin verilmezse ikisi de konumsuz çalışır.
- Bildir sekmesi ihbarı `POST /api/reports` ile gönderir. Asistanın "İhbar formunu aç" butonu formu önceden doldurur, kullanıcı kontrol edip kendisi gönderir.

Vatandaş uygulamasının Android sürümü Flutter ile yazıldı. Gerekenler: Flutter 3.47+ ve Android SDK.

```bash
cd mobile
flutter pub get
flutter run                 # bağlı telefonda / emülatörde çalıştırır
flutter build apk --debug   # → mobile/build/app/outputs/flutter-apk/app-debug.apk
flutter test                # kural ve veri testleri (internet gerekmez)
```

**Ana sayfa kartları ve veri kaynakları** (`mobile/lib/data/`):

| Kart | Kaynak | İnternet yoksa |
|---|---|---|
| Hava durumu + buzlanma/kar uyarısı | Open-Meteo | örnek veri |
| Hava kalitesi | Open-Meteo Air Quality | örnek veri |
| Son depremler | AFAD Deprem API | örnek veri |
| Namaz vakitleri | Aladhan API (Diyanet yöntemi) | örnek veri |
| Haberler | Haberler.com Erzincan RSS (fotoğraflı) → Google Haberler RSS | örnek veri |
| Kesintiler, yol durumu, nöbetçi eczaneler, etkinlikler, toplu taşıma, duyurular | açık kaynak yok → örnek veri (yol durumu hava kuralıyla canlı güncellenir) | — |

- Her kart bağımsız yüklenir. Biri hata verse diğerleri çalışmaya devam eder, demo çökmez. Örnek veri kullanılan kartlarda "Örnek veri" yazar.
- Asistan (Gemini function calling) için şehir araçları `mobile/lib/data/tools.dart` dosyasındadır: `getWeather`, `getAirQuality`, `getEarthquakes`, `getOutages`, `getPharmacies`, `getRoads`, `getNews`, `getEvents`, `getAnnouncements`, `getTransit`, `getPrayerTimes`. Hepsi parametresiz çalışır, JSON döndürür ve hata fırlatmaz.
- Erişilebilirlik:
  - Uygulama içinden yazı boyutu seçilebilir (Normal / Büyük / Çok büyük). Bu seçim telefonun kendi yazı boyutuyla çarpılır.
  - Dokunma alanları en az 56 px.
  - Durumlar yalnızca renkle değil, simge ve yazıyla da gösterilir.
- Kriz modunda tema kırmızıya döner ve uygulama Acil sekmesine geçer. Firebase bağlanana kadar bu mod "Tт" menüsündeki önizleme anahtarıyla açılıp kapanır.

## Çalışma mantığı ve özgün yönler

_TODO_

## Kullanılan Kaynaklar (API'ler, kütüphaneler, yapay zekâ araçları)

> Hackathon kuralı: kullanılan tüm üçüncü taraf kaynaklar burada belirtilir.

- **Yapay zekâ araçları (geliştirme):** Claude (Anthropic) — planlama, proje iskeleti ve kod yardımı
- **Spring Initializr** — sunucu proje iskeleti
- **Google Gemini API** — LLM asistan, yedek sınıflandırma
- **Ollama** (ollama.com) + **Qwen2.5 3B** (Alibaba, Apache 2.0) — yerel dil modeli: asistan ekranında "Yerel model" seçilince veri laptoptan çıkmaz (KVKK seçeneği)
- **Open-Meteo** — hava durumu / hava kalitesi
- **OpenStreetMap** — harita karoları; dijital ikizdeki yol ve mahalle verisi Overpass API ile OSM'den indirildi (© OpenStreetMap katkıcıları, ODbL). Mahalle sınırları OSM merkez noktalarından yaklaşık olarak üretildi, nüfuslar tahminidir (`server/tools/twin/README.md`).
- **Open-Meteo** — dijital ikizde yol durumu için zemin sıcaklığı, yağış ve kar
- **Deprem senaryosu modeli** — şiddet: Bakun, W. H. ve Wentworth, C. M. (1997), *Estimating earthquake location and magnitude from seismic intensity data*, BSSA 87(6); hasar ve insan etkisi oranları ekibin kaba kabulüdür (bilimsel tahmin değildir). 1992 Erzincan depremi bilgileri (13 Mart 1992, Ms 6.8, şehirde IX şiddet) genel kaynaklardan; merkez üssü yaklaşıktır.
- **H2 Database** — testler ve Supabase'siz yerel demo sunucusu
- **Triyaj eğitim verisi** — sentetik; Gemini ve Claude ile üretildi. Üslup için Şikayetvar'daki herkese açık şikayetler incelendi, metinleri eğitimde kullanılmadı. Ayrıntı: `triage/data/README.md`
- **Triyaj dil modeli** — `intfloat/multilingual-e5-base` (Hugging Face, MIT lisansı). Cümle vektörleri için hazır kullanıldı, üstündeki sınıflandırıcıyı biz eğittik. Kütüphaneler: scikit-learn, sentence-transformers, FastAPI
- **Gemma** (`gemma4:e2b`, Google; Ollama üzerinden) — triyaj yedeği: kendi modelimiz emin değilse ihbar metni laptoptaki bu hazır modele sorulur
- **RAG dokümanları** (`server/src/main/resources/rag-docs/`): AFAD deprem bilinçlendirme rehberleri (afad.gov.tr), 112 Acil Çağrı Merkezi (112.gov.tr), AFAD deprem bilgileri (deprem.afad.gov.tr), Karayolları Genel Müdürlüğü kış uyarıları (kgm.gov.tr). Metinler bu kaynaklardan özetlenerek Claude yardımıyla yazıldı; her dosyanın başında kaynağı ve tarihi var.
- **Mobil uygulama (`mobile/`):** Flutter, Dart paketleri (shared_preferences, http, http_parser, url_launcher, xml, flutter_localizations, geolocator: telefon konumu, flutter_map ve latlong2: Erzincan ulaşım haritası; internetsiz acil durum ağı için flutter_blue_plus: LoRa kartlarına Bluetooth LE bağlantısı, crypto: TC kodu ve kapatma sırrı için SHA-256, qr_flutter ve mobile_scanner: kişi kodu QR'ı gösterme/okutma, permission_handler: Bluetooth ve kamera izinleri; engelli modu için flutter_tts: telefonun Türkçe sesiyle sesli okuma, vibration: işitme engelliler için kriz titreşimi; image_picker: ihbar fotoğrafı için kamera ve galeri), Material Icons
- **Open-Meteo Air Quality** — hava kalitesi
- **AFAD Deprem API** (deprem.afad.gov.tr) — son depremler
- **Aladhan API** — namaz vakitleri (Diyanet hesaplama yöntemi)
- **Haberler.com Erzincan RSS** — ana sayfadaki fotoğraflı, kayan haber şeridi
- **Google Haberler RSS** — Erzincan haber başlıkları (yedek kaynak)
- **e-Devlet TİTCK nöbetçi eczane sorgulama** — resmî liste bağlantısı
- **Deprem anı rehberi** (mobil Acil sekmesi) — AFAD'ın deprem anında ve sonrasında yapılması gerekenler önerilerinden Claude yardımıyla özetlendi; acil numaralar 112, 185, 186, 187. **Yol tarifi** bağlantısı Google Haritalar'a açılır (anahtar gerekmez).
- _TODO: Kandilli…_
