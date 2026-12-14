# GÖREVLER

Her kişi kendi bölümünü planlar ve günceller. Teknoloji, klasörler ve API sözleşmesi için bkz. `CLAUDE.md`.

Öncelikler:
- **P0:** demo için şart
- **P1:** önemli
- **P2:** zaman kalırsa

Biten görevi `[x]` ile işaretle. Yeni görev eklemek serbest.

---

## 0. Ortak kurulum (ilk iş, `main`'e girer)

**Spring (`server/`)**
- [x] P0 — Spring Boot 4.2 iskeleti (Java 17). Bağımlılıklar:
  - Web
  - Data JPA
  - PostgreSQL
  - Validation
  - Spring AI (Gemini + pgvector)
- [x] P0 — Paket yapısı: `common`, `daily`, `report`, `emergency`, `assistant`, `panel`
- [x] P0 — `common/`:
  - CORS ayarı
  - Global hata yönetimi
  - `X-Device-Id` ve `X-Admin-Key` işleme
  - `CityMode` entity + `GET/PUT /api/city-mode`

**Flutter (`app/`)**
- [x] P0 — Flutter iskeleti: `main.dart` + `main_panel.dart` giriş noktaları, klasör yapısı
- [x] P0 — `core/`:
  - API istemcisi (`API_BASE_URL` `--dart-define` ile verilir)
  - Cihaz kimliği (UUID)
  - Ortak modeller
  - CityMode servisi (5 saniyede bir polling, kriz modu değişimini dinleme)

**Altyapı ve gizli bilgiler**
- [ ] P0 — Supabase projesi: PostgreSQL + pgvector eklentisi + Storage bucket (`reports`)
- [x] P0 — Veritabanı şeması: `server/src/main/resources/db/` altındaki SQL
- [x] P0 — `.gitignore`: `.env`, `application-local.yml`, Firebase JSON'ları
- [x] P0 — `server/.env.example` (application-local.yml yerine .env kullanılıyor)
- [ ] P0 — Gemini API anahtarı (Google AI Studio)

**Seed verisi ve yayına alma**
- [ ] P0 — Seed verisi (`db/seed.sql` içinde ÖRNEK toplanma alanları ve ihbarlar var; gerçek konumlarla değiştirilmeli):
  - Erzincan mahalleleri
  - Toplanma alanları (gerçek konumlar)
  - Örnek ihbarlar, duyurular ve kesintiler
- [ ] P1 — Firebase projesi (sadece FCM): Android uygulaması kaydı + servis hesabı
- [ ] P0 — Demo ağı provası: laptop + telefon hotspot, laptop IP'si ile `API_BASE_URL`, güvenlik duvarında 8080/8000 izinleri

---

## 1. Emircan — Günlük kısım + uygulama arayüzü

**Flutter arayüzü**
- [x] P0 — Uygulama kabuğu, alt menü: Ana Sayfa · Asistan · Bildir · Acil — `mobile/` içinde hazır
- [x] P0 — Tema ve tasarım sistemi: renkler, kart bileşeni, tipografi — `mobile/` içinde hazır
  - Kriz modunda kırmızı tema
  - Kriz modunda menü değişir (Musa ile birlikte)
- [x] P0 — Ana sayfa kartları: hava, buzlanma uyarısı, son depremler — `mobile/` içinde hazır
- [x] P1 — Ana sayfa kartları: kesintiler, eczaneler, haberler, yol durumu — `mobile/` içinde hazır
- [x] P1 — Duyuru banner'ı (`GET /api/announcements`) — `mobile/`, 20 sn'de bir yenilenir, fotoğraflı duyuru destekli
- [x] P1 — "Günaydın" brifing kartı (`GET /api/daily/briefing`, Temel sağlar) — `mobile/` "Günün özeti"

- [x] Ek: kayan fotoğraflı haberler, hava kalitesi, namaz vakitleri, etkinlikler, toplu taşıma, kayıt ekranı, ayarlar — `mobile/`
- [x] `mobile/` Spring API'ye bağlandı: kriz modu (5 sn yoklama), duyurular, günün özeti, asistan sohbeti, cihaz kaydı
- [ ] `mobile/` için kalan: İhbar ve Acil (SOS) ekranları — İzzet'in ve Musa'nın sunucu uçları hazır olunca

**Spring servisleri (`daily/`)**
- [ ] P0 — `WeatherService`: Open-Meteo, anlık + saatlik + 7 günlük tahmin, buzlanma ve kar uyarısı kuralı
- [ ] P0 — `EarthquakeService`: AFAD/Kandilli. Olmazsa seed verisi.
- [ ] P1 — `AirQualityService`: Open-Meteo Air Quality, PM2.5
- [ ] P1 — `OutageService` (su, elektrik ve doğalgaz kesintileri), `PharmacyService` (nöbetçi eczane), `RoadService` (Sakaltutan, Kızıldağ, Kemah yolu). Hepsi seed verisinden.
- [ ] P1 — `NewsService`: RSS veya seed
- [ ] P2 — Etkinlikler, namaz vakitleri, toplu taşıma saatleri

**Asistan için not**
- [ ] P0 — Servis metotları saf olmalı ve sade DTO döndürmeli. Temel bunları asistan araçları (`@Tool`) olarak kullanacak.

---

## 2. İzzet — İhbar + triyaj modeli

**Python triyaj servisi (`triage/`)**: sözleşme ve kategori listesi için bkz. `CLAUDE.md` → "İhbar triyajı"
- [x] P0 — FastAPI iskeleti: `POST /triage`, `GET /health`
- [x] P0 — Eğitim verisi: kategori başına örnek ihbar metinleri (Türkçe)
  - Gerçek veri bulunamazsa sentetik veri üretilebilir. Kaynak README'de yazılır.
- [x] P0 — Metin sınıflandırma modeli (öneri: TF-IDF + LogisticRegression ile hızlı başla). Eğitim betiği `model/train.py`, kaydedilmiş model `model/`.
- [x] P0 — Aciliyet puanı: model + kural tabanlı ayar (risk kelimeleri, kriz modu), `reasons[]` açıklamaları
- [x] P0 — Kategori → birim eşlemesi (Fen İşleri, Zabıta, Su ve Kanalizasyon, Park Bahçeler, AFAD...)
- [ ] P1 — Doğruluk ölçümü (test seti, karışıklık matrisi). Sunumda jüriye gösterilecek.
- [ ] P2 — Fotoğraf sınıflandırma (hazır bir görsel model, örn. CLIP ile zero-shot)
- [ ] P2 — Türkçe BERT ile daha güçlü bir model

**Flutter ekranları**
- [x] P0 — Bildirim formu: kategori (ikonlu kutular, tür kategoriden çıkar), açıklama, fotoğraf (kamera/galeri), konum — `mobile/` (Emircan)
- [ ] P0 — Konum: GPS + haritadan nokta seçme (`flutter_map`)
- [x] P0 — Gönderimden önce triyaj: `POST /api/reports/classify`. Yazınca tahmin (kategori, aciliyet, birim, kaynak) gösterilir, kullanıcı "Seç" ya da başka kutu seçer — `mobile/` (Emircan)
- [x] P0 — "Bildirimlerim" ekranı: durum takibi (alındı / işlemde / çözüldü) — `mobile/` (Emircan)
- [ ] P1 — Yakındaki bildirimler haritası
- [x] P1 — "Ben de yaşıyorum" desteği (`support_count`) — mobil: Bildir formunda yakındaki (100 m) aynı ihbar kartı, tek dokunuşla destek (Emircan)
- [ ] P1 — Yardım talebi + gönüllü eşleştirme. Örnek: yaşlıya market alışverişi, kar küreme.

**Spring servisleri (`report/`)**
- [x] P0 — `POST /api/reports` (multipart). Fotoğraf şimdilik laptopta `server/uploads/reports/` altında, Supabase Storage kurulunca `ReportPhotoStore` değişir.
- [x] P0 — `GET /api/reports` (filtreler), `GET /api/reports/{id}`, `PATCH /api/reports/{id}/status`
- [x] P0 — `POST /api/reports/classify`: Python servisini çağırır (`TRIAGE_URL`). Yedekleme zinciri: model → Gemini (Temel'in fonksiyonu) → anahtar kelime kuralları.
- [x] P1 — Yakın konumdaki aynı kategori ihbarları birleştirme
- [ ] P2 — Çözülen bildirim için "önce / sonra" fotoğrafı

**Asistan için not**
- [ ] P0 — `ReportService.findReports(...)` ve `ReportService.createDraft(...)` metotları asistan aracı olarak kullanılacak.

---

## 3. Musa — Acil durum (kriz modu)

**Flutter ekranları**
- [ ] P0 — Kriz modu (`core` içindeki CityMode servisi `CRISIS` dönünce) uygulama dönüşür:
  - Kırmızı tema
  - Ana sayfa yerine kriz ekranı
  - Menü değişir
- [x] P0 — "Güvendeyim" / "Yardım lazım" butonları → `POST /api/safety-checks` (Emircan: önce LoRa kartı, internet varsa sunucu da; kart yoksa sadece sunucu)
- [x] P0 — En yakın toplanma alanı: harita + mesafe + "yol tarifi" (Google Maps linki) (Emircan, internetsiz yedek listeli)
- [ ] P0 — Acil ihtiyaç bildirimi: enkaz, yaralı, su, barınma, ilaç → `POST /api/reports` (type: ACIL)
- [ ] P1 — FCM push alma: uygulama kapalıyken "KRİZ MODU" bildirimi gelir, dokununca kriz ekranı açılır
- [x] P1 — Deprem anı rehberi: çök-kapan-tutun, enkaz altındaysan ne yapmalı. Çevrimdışı çalışan statik içerik. (Emircan)
- [x] P1 — Acil numaralar (112, AFAD, itfaiye), tek dokunuşla arama (Emircan: 112 tek numara + 185/186/187)
- [ ] P2 — Yakınlarım listesi: yakınların güvende olup olmadığını görme
- [ ] P2 — Düdük/fener butonu (ekranı yanıp söndürme + ses)

**Spring servisleri (`emergency/`)**
- [x] P0 — `SafetyCheck` entity + `POST /api/safety-checks` + `GET /api/safety-checks/summary` (Emircan yazdı, `emergency/safety/`)
- [x] P0 — `AssemblyPointService`: en yakın toplanma alanları (Haversine mesafe) + `GET /api/assembly-points` (Emircan, `emergency/assembly/`)
- [ ] P1 — FCM gönderimi: `common/` içindeki FCM servisi. Kriz modu açılınca tüm cihazlara push (Temel ile birlikte).

**Asistan için not**
- [ ] P0 — `AssemblyPointService.findNearest(lat, lng)` metodu asistan aracı olarak kullanılacak.

---

## 4. Temel — Web paneli + LLM asistan

**LLM asistan (Spring `assistant/` + Flutter `features/assistant/`)**
- [x] P0 — Spring AI + Gemini kurulumu. Sağlayıcı ayardan seçilecek (`app.ai.provider`).
- [ ] P0 — `POST /api/assistant/chat`: araçlar (`@Tool`) diğer servisleri sarar. (Veritabanı araçları ✅: ihbarlar, toplanma alanları, duyurular, şehir durumu. Emircan'ın servisleri bekleniyor.)
- [x] P0 — Normal ve kriz modu için ayrı system prompt'lar (`resources/prompts/`)
- [x] P0 — Gemini hata verirse yedek: kriz modunda sabit güvenlik rehberi döner
- [ ] P1 — Gemini ile yedek sınıflandırma servis metodu (`classifyWithLlm`). İzzet'in triyaj zincirinde ikinci adım olarak kullanılır. Kategori listesi `CLAUDE.md`'deki ile aynı olmalı.
- [x] P0 — Flutter sohbet ekranı + hazır soru önerileri. Örnek: "Bugün Kemah yoluna çıkılır mı?", "Mahallemde kesinti var mı?"
- [x] P1 — RAG 4a: `rag-docs/` dokümanları (AFAD rehberleri, belediye hizmetleri, ihbar birimleri, acil numaralar) → pgvector. Değişiklik takibi: `knowledge_docs` tablosu (hash, kaynak, çekilme tarihi, geçerlilik). Cevaplarda kaynak + tarih.
- [ ] P1 — RAG 4b: Panelden duyuru yayınlanınca anında bilgi tabanına eklenir + panelde "Bilgi tabanını güncelle" butonu (`POST /api/assistant/knowledge/refresh`)
- [ ] P2 — RAG 4c: Açılışta ve sunucu açıkken günlük otomatik güncelleme: RSS ve resmi web kaynakları, sadece değişen içerik yeniden işlenir
- [x] P1 — `GET /api/daily/briefing`: Günaydın özeti
- [x] P1 — Sohbetten ihbar: `createReportDraft` aracı + onay butonu (`actions[]`)
- [x] P2 — Yerel model (Ollama + Gemma 3 4B), KVKK seçeneği olarak. Asistan ekranında Gemini / Yerel model seçici
- [x] P2 — Streaming cevap (SSE) _(sesli soru yapılmadı)_

**Web paneli (Flutter web, `main_panel.dart` + `features/panel/`)**
- [x] P0 — İhbar haritası + liste: aciliyete göre sıralı, filtreler
- [x] P0 — İhbar durumunu değiştirme (`PATCH /api/reports/{id}/status`)
- [x] P0 — **Kriz modu aç/kapat butonu** (`PUT /api/city-mode`)
- [x] P0 — Kriz görünümü:
  - Güvende / yardım bekleyen sayıları ve haritası
  - Acil talep kuyruğu
- [x] P1 — Duyuru yayınlama (`POST /api/announcements`)
- [x] P1 — İstatistikler: kategori dağılımı, mahalle bazlı yoğunluk
- [x] P0 — Dijital ikiz veri doğruluğu: bilinmeyen/eski veri, ihbar ve yetkili işareti ayrımı, geçmiş kayıt sınırları, temsili deprem modeli ve toplanma/barınma ayrımı (docs/DIJITAL_IKIZ_DOGRULUK.md)
- [x] P1 — Dijital ikiz A: yol durumu (buz / kar / ıslak), tahmini trafik, mahalle riski haritası (`GET /api/panel/twin`, `GET /api/map/layers`)
- [x] P1 — Dijital ikiz B: deprem simülasyonu (1992 Erzincan + varsayımsal senaryolar, `POST /api/panel/twin/simulate`)
- [x] P2 — Dijital ikiz C: geçmişi oynatma (`?at=` + `GET /api/panel/twin/timeline`, zaman çubuğu)
- [x] P2 — Dijital ikiz D: panelden elle yol işaretleme (kapalı / buzlu) + asistan aracı `getRoadConditions`
- [x] P1 — Akıllı operasyonlar: durak sayımı, örnek araç ataması ve ek sefer karşılaştırma simülasyonu
- [x] P1 — Yol/ihbar gerekçeleriyle tuzlama öncelik listesi
- [x] P1 — Ayrı saha sayımı ve kapasite sınırlarıyla alternatif toplanma alanı önerileri
- [x] P1 — Konum/kategori/gün bazlı tekrarlayan ihbar analizi
- [x] P1 — Açıkça etiketli sunum senaryosu ve mobil sefer simülasyonu görünümü

---

## 5. Teslim ve sunum (herkes)

**Teslim**
- [ ] P0 — README.md:
  - Proje adı ve ekip
  - Problem ve çözüm
  - Teknolojiler
  - Kurulum adımları
  - Çalışma mantığı ve özgün yönler
  - **Kullanılan kaynaklar, API'ler ve AI araçları**
- [ ] P0 — Son push 22:00'den önce (21:30'da her şey `main`'de)

**Sunum (10 dakika, soru-cevap dahil)**
- [ ] P0 — Demo senaryosu:
  1. Günlük kullanım
  2. İhbar
  3. Asistan
  4. Panelden kriz modu açılır
  5. Telefonlar dönüşür
  6. Asistan kriz rehberi olur
- [ ] P0 — Sunum slaytları:
  - Problem, çözüm, mimari diyagramı, gelecek vizyonu
  - Vizyon kısmında: yerel model / KVKK, AFAD entegrasyonu, çevrimdışı mod
- [ ] P0 — Demo provası: sunum laptopunda Spring + triyaj + panel çalışıyor, telefon hotspot üzerinden bağlı. APK telefona önceden kurulu.
