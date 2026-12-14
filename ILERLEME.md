# İLERLEME

Herkes yalnızca **kendi bölümünü** günceller. Bu dosya merge çakışmalarını azaltmak için bölümlere ayrılmıştır.

**Ne zaman güncellenir:** Her görev bittiğinde ya da yaklaşık saatte bir.

**Log satırı formatı:** `HH:MM — ne yapıldı / ne yapılıyor`

**"Diğerlerine hazır olanlar":** Başkalarının kullanabileceği hazır parçalar buraya yazılır. Fonksiyon, bileşen ve koleksiyon adlarını belirt.

---

## Genel durum

| Alan | Kişi | Durum | Not |
|---|---|---|---|
| Ortak kurulum | Herkes | 🔨 Devam ediyor | İskelet `main`'de. Kalan: Supabase, Gemini anahtarı, gerçek seed, FCM, deploy |
| Günlük kısım + arayüz | Emircan | ⏳ Başlamadı | |
| İhbar | İzzet | ⏳ Başlamadı | |
| Acil durum | Musa | ⏳ Başlamadı | |
| Panel + LLM | Temel | ⏳ Başlamadı | |

Durum işaretleri: ⏳ Başlamadı · 🔨 Devam ediyor · ✅ Bitti · 🚧 Engellendi

---

## Emircan — Günlük kısım + arayüz

**Şu an:**

**Log:**
-

**Diğerlerine hazır olanlar:**
-

**Engeller / ihtiyaçlar:**
-

---

## İzzet — İhbar

**Şu an:**

**Log:**
- 14 Aralık: Triyaj verisine gerçek şikayet üslubunda 1817 örnek eklendi (kategori başına en az 100), model yeniden eğitildi. eval.csv %96,7, çapraz doğrulama %83,3.
- 14:30 — Triyaj aciliyet kuralları düzeltildi: ifadeler artık kelime başından aranıyor ("bakımsız" → "akım", "kanalizasyon" → "kan" yanlış eşleşmeleri giderildi), Türkçe karaktersiz yazım da tanınıyor. Testler: `triage/tests/test_rules.py`.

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

**Şu an:** Ortak kurulum iskeleti bitti, `main`'e gönderildi.

**Log:**
- 11:47 — Ortak iskelet: `server/` (Spring Boot 4.2, common paketi, city-mode + devices uçları, schema/seed SQL), `app/` (Flutter: core, kabuk, alt menü, kriz teması, panel sayfasında kriz modu butonu), `triage/` (FastAPI + kural tabanlı triyaj + eğitim betiği).

**Diğerlerine hazır olanlar:**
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
- **Sunucu:** Spring Boot 4.2 + Java 17. Render'da ücretsiz çalışacak, UptimeRobot sunucunun uyumasını önleyecek. Sunum günü laptopta yedek sunucu hazır olacak.
- **Veritabanı:** Supabase PostgreSQL + pgvector. İhbar fotoğrafları Supabase Storage'da.
- **Push bildirim:** Kriz modu için Firebase Cloud Messaging (FCM). Firebase yalnızca push için kullanılıyor.
- **LLM:** Gemini, Spring AI üzerinden; function calling (araçlar) ve RAG (pgvector).
  - Sağlayıcı ayardan değiştirilebilir.
  - Zaman kalırsa Ollama ile yerel bir model (Gemma) eklenecek. Yetkililer KVKK gerekçesiyle isterse bu model kullanılabilecek.
- **İhbar triyajı:** Kendi modelimiz olacak. Python + FastAPI mikroservisi (`triage/`), sahibi İzzet.
  - Spring bu servisi çağırır.
  - Yedekleme zinciri: model → Gemini → anahtar kelime kuralları.
- **Kimlik:** Hesap yok. Cihaz kimliği (`X-Device-Id`) kullanılacak. Panel `X-Admin-Key` ile korunacak.
