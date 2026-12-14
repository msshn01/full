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

- **`main`:** Ortak kurulum (iskelet, `shared/`, `lib/firebase.ts`) ilk iş olarak `main`'e girer. Herkes kendi branch'ini `main`'den açar.
- **Kendi branch'ini güncel tut:** Düzenli olarak `git pull origin main` ile çek. Çakışmayı kendi branch'inde çöz.
- **Merge:** Çalışan ve bozuk olmayan özellikler `main`'e Pull Request ile merge edilir. Gün içinde sık merge et, en sona bırakma.
- **Push:** Kendi branch'ine sık push et. Hem yedek olur hem commit geçmişi düzenli görünür.

## Proje

Hackathon'26 (GDG on Campus EBYÜ) — Tema: **Akıllı şehir, hayatı kolaylaştıran sistem.**

Erzincan için tek bir şehir uygulaması. Uygulamanın dört parçası var:

1. **Günlük kısım:** hava durumu, hava kalitesi, yol durumu, kesintiler, nöbetçi eczaneler, haberler, etkinlikler, son depremler.
2. **LLM asistan:** uygulamanın canlı verisini kullanarak şehirle ilgili soruları yanıtlar (Gemini + function calling).
3. **İhbar kısmı:** ihbar, arıza, tamir ve yardım talepleri. Fotoğraflar yapay zekâyla sınıflandırılır, aciliyet puanı verilir.
4. **Acil durum kısmı:** kriz modu açılınca (örneğin deprem) uygulamanın tamamı kriz uygulamasına dönüşür.

Belediye ve AFAD tarafı için ayrıca bir **web paneli** var: bildirimler, harita, kriz modunu açma/kapama ve duyuru yayınlama.

**Ana mesaj:** "Her gün kullandığınız şehir uygulaması, deprem anında hayat kurtaran uygulamaya dönüşür. Kriz anında kimse yeni uygulama indirmez."

## Ekip ve sorumluluk alanları

| Kişi | Alan | Klasör |
|---|---|---|
| Emircan | Günlük kısım + uygulama arayüzü (kabuk, alt menü, tema) | `src/features/daily/`, `src/app/` |
| İzzet | İhbar kısmı | `src/features/report/` |
| Musa | Acil durum kısmı / kriz modu | `src/features/emergency/` |
| Temel | Web paneli + LLM asistan | `src/features/panel/`, `src/features/assistant/`, `src/lib/ai/` |

**Kural:** Herkes kendi klasöründe çalışır. Ortak dosyalara (`src/shared/`, `src/lib/firebase.ts`, `CLAUDE.md`) dokunmadan önce ekibe haber verilir.

## Teknoloji

- **Ön yüz:** React + Vite + TypeScript + Tailwind CSS
- **Routing:** `/` vatandaş uygulaması (mobil görünüm), `/panel` belediye/AFAD paneli
- **Harita:** Leaflet + OpenStreetMap (API anahtarı gerekmez)
- **Veri:** Firebase (Firestore, Auth, Storage)
- **Yapay zekâ:** Google Gemini API (sohbet, function calling, görsel sınıflandırma)
- **Dış veri:**
  - Open-Meteo (hava durumu + hava kalitesi, anahtarsız)
  - AFAD/Kandilli (son depremler)
  - RSS (haberler)
  - Gerçek kaynak bulunamayan veriler için seed verisi

## Klasör yapısı

```
src/
  app/                  # Uygulama kabuğu, alt menü, routing (Emircan)
  features/
    daily/              # Günlük kısım (Emircan)
    report/             # İhbar (İzzet)
    emergency/          # Acil durum / kriz modu (Musa)
    assistant/          # LLM asistan arayüzü (Sen)
    panel/              # Belediye/AFAD web paneli (Sen)
  lib/
    firebase.ts         # Firebase bağlantısı (ortak)
    ai/                 # Gemini çağrıları, araç (tool) tanımları (Sen)
    data/               # Dış veri servisleri: hava, deprem, RSS (Emircan)
  shared/
    types.ts            # Ortak veri tipleri — VERİ SÖZLEŞMESİ
    CityModeContext.tsx # mode: "normal" | "crisis" (ortak, Musa sahibi)
seed/                   # Demo verisi: mahalleler, toplanma alanları, örnek ihbarlar
```

## Veri sözleşmesi (Firestore)

Ekip birbirine yalnızca bu yapılar üzerinden bağlıdır. **Bunları değiştirmeden önce herkese haber ver.**

```ts
// cityState/current
{ mode: "normal" | "crisis"; message?: string; updatedAt: Timestamp }

// reports/{id}
{ type: "ihbar" | "ariza" | "yardim" | "acil";
  category: string;              // altyapi, trafik, cevre, guvenlik, enkaz, saglik, su, barinma...
  description: string;
  photoUrl?: string;
  location: { lat: number; lng: number };
  neighborhood?: string;
  urgency: 1 | 2 | 3 | 4 | 5;    // AI tarafından atanır
  department?: string;           // AI tarafından atanır (Fen İşleri, Zabıta, ...)
  status: "alindi" | "islemde" | "cozuldu";
  userId: string;
  createdAt: Timestamp }

// safetyChecks/{id}
{ userId: string; status: "guvende" | "yardim";
  location: { lat: number; lng: number }; needs?: string[]; createdAt: Timestamp }

// announcements/{id}
{ title: string; body: string; level: "info" | "uyari" | "acil"; createdAt: Timestamp }

// assemblyPoints/{id}
{ name: string; neighborhood: string; location: { lat: number; lng: number }; capacity?: number }
```

**Kim neyi okuyor/yazıyor:**
- **İzzet** `reports` koleksiyonuna yazar. Panel ve asistan bu koleksiyonu okur.
- **Panel** (`/panel`) `cityState.mode` alanını yazar. **Musa'nın** kriz modu bu alanı dinler.
- **Musa** `safetyChecks` koleksiyonuna ve `reports` (type: "acil") koleksiyonuna yazar.
- **Emircan'ın** `src/lib/data/` altındaki fonksiyonları, asistanın araçları (tools) olarak da kullanılır. Bu yüzden saf fonksiyon olmalı ve JSON döndürmeli.

## Çalışma kuralları (hackathon kuralları dahil)

- **Commit:** Sık ve küçük commit at. Tek seferde dev bir commit atan takım diskalifiye olabilir.
  - Mesaj formatı: `[alan] kısa açıklama`. Örnek: `[report] fotoğraf yükleme eklendi`.
- **Teslim:** 22:00'den sonra commit ve push kesinlikle yok (bkz. en üstteki kural).
- **Branch:** Herkes kendi branch'inde çalışır. Ayrıntılar "Repo ve branch'ler" bölümünde.
- **API anahtarları ASLA commit edilmez — repo public!**
  - Anahtarlar `.env.local` dosyasına yazılır (`.gitignore`'da olmalı).
  - Örnek değerler `.env.example` dosyasında tutulur.
  - Değişken adları: `VITE_GEMINI_API_KEY`, `VITE_FIREBASE_*`
- **Kaynak bildirimi:** Kullanılan her dış kaynak (API, kütüphane, hazır kod, yapay zekâ aracı — Claude dahil) README'deki "Kullanılan Kaynaklar" bölümüne eklenir. Bu bir hackathon kuralıdır.
- **Dil:** Arayüz metinleri Türkçe. Kod (değişken ve fonksiyon adları) İngilizce olabilir.
- **Demo:** Demo hiçbir koşulda çökmemeli.
  - Dış API veya Gemini hata verirse seed verisi ya da kural tabanlı bir yedek devreye girer.
  - Yükleme ve hata durumları her ekranda ele alınır.
- **Kendini anla:** Jüri soru soracak. Herkes kendi kısmının nasıl çalıştığını anlatabilmeli.

## Claude için talimatlar

- Oturum başında `GOREVLER.md` dosyasındaki kendi bölümünü ve `ILERLEME.md` dosyasını oku.
- Sadece oturumu açan kişinin sorumluluk alanındaki klasörlerde değişiklik yap. Ortak dosyalara dokunman gerekiyorsa önce sor.
- Veri sözleşmesine uy. Değiştirmek gerekiyorsa değişikliği öner, kendi başına uygulama.
- Bir görev bittiğinde:
  - `ILERLEME.md` dosyasında ilgili kişinin bölümünü güncelle.
  - `GOREVLER.md` dosyasındaki kutucuğu işaretle (`[x]`).
- Gizli anahtarları asla koda veya commit'e yazma.
