# İLERLEME

Herkes yalnızca **kendi bölümünü** günceller. Bu dosya merge çakışmalarını azaltmak için bölümlere ayrılmıştır.

**Ne zaman güncellenir:** Her görev bittiğinde ya da yaklaşık saatte bir.

**Log satırı formatı:** `HH:MM — ne yapıldı / ne yapılıyor`

**"Diğerlerine hazır olanlar":** Başkalarının kullanabileceği hazır parçalar buraya yazılır. Fonksiyon, bileşen ve koleksiyon adlarını belirt.

---

## Genel durum

| Alan | Kişi | Durum | Not |
|---|---|---|---|
| Ortak kurulum | Herkes | ⏳ Başlamadı | |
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

- **Mobil uygulama:** Flutter (Android öncelikli).
- **Web paneli:** Flutter web. Mobil ile aynı proje, giriş noktası `main_panel.dart`.
- **Sunucu:** Spring Boot 3 + Java 21. Render'da ücretsiz çalışacak, UptimeRobot sunucunun uyumasını önleyecek. Sunum günü laptopta yedek sunucu hazır olacak.
- **Veritabanı:** Supabase PostgreSQL + pgvector. İhbar fotoğrafları Supabase Storage'da.
- **Push bildirim:** Kriz modu için Firebase Cloud Messaging (FCM). Firebase yalnızca push için kullanılıyor.
- **LLM:** Gemini, Spring AI üzerinden; function calling (araçlar) ve RAG (pgvector).
  - Sağlayıcı ayardan değiştirilebilir.
  - Zaman kalırsa Ollama ile yerel bir model (Gemma) eklenecek. Yetkililer KVKK gerekçesiyle isterse bu model kullanılabilecek.
- **İhbar triyajı:** Kendi modelimiz olacak. Python + FastAPI mikroservisi (`triage/`), sahibi İzzet.
  - Spring bu servisi çağırır.
  - Yedekleme zinciri: model → Gemini → anahtar kelime kuralları.
- **Kimlik:** Hesap yok. Cihaz kimliği (`X-Device-Id`) kullanılacak. Panel `X-Admin-Key` ile korunacak.
