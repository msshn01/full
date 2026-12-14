# GÖREVLER

Her kişi kendi bölümünü planlar ve günceller. Öncelikler:
- **P0:** demo için şart
- **P1:** önemli
- **P2:** zaman kalırsa

Biten görevi `[x]` ile işaretle. Yeni görev eklemek serbest.

---

## 0. Ortak kurulum (ilk iş, birlikte)

- [x] P0 — Repo + Vite/React/TS/Tailwind iskeleti + klasör yapısı (bkz. `CLAUDE.md`) — Emircan, `emir` branch'inde
- [ ] P0 — Firebase projesi oluşturma (Firestore, Storage, Auth — anonim giriş)
- [x] P0 — `.env.example`, `.gitignore` içinde `.env.local`
- [ ] P0 — `src/shared/types.ts`: veri sözleşmesinin TypeScript tipleri
- [ ] P0 — `CityModeContext`: `cityState/current` belgesini dinleyen context
- [ ] P0 — Seed verisi:
  - Erzincan mahalleleri
  - Toplanma alanları (gerçek konumlar)
  - Örnek ihbarlar, duyurular ve kesintiler

---

## 1. Emircan — Günlük kısım + uygulama arayüzü

**Arayüz kabuğu**
- [x] P0 — Mobil uygulama altyapısı: Capacitor ile Android (APK) — `npm run android:apk`
- [x] P0 — Flutter mobil uygulama (`mobile/`), Android'de çalışıyor
- [x] P0 — Mobil görünümlü uygulama kabuğu, alt menü: Ana Sayfa · Asistan · Bildir · Acil
- [x] P0 — Tema ve tasarım sistemi (renkler, kart bileşeni, tipografi). Kriz modunda kırmızı tema. + Yazı boyutu ayarı (Normal/Büyük/Çok büyük)
- [x] P1 — Bildirim/uyarı banner'ı (`announcements` yapısıyla; Firebase gelene kadar seed)

**Ana sayfa kartları**
- [x] P0 — Hava durumu: anlık, saatlik ve 7 günlük tahmin (Open-Meteo)
- [x] P0 — Buzlanma/kar uyarısı (sıcaklık + yağışa göre kural)
- [x] P0 — Son depremler (AFAD/Kandilli; olmazsa seed)
- [x] P1 — Hava kalitesi / PM2.5 (Open-Meteo Air Quality)
- [x] P1 — Su, elektrik ve doğalgaz kesintileri (seed)
- [x] P1 — Nöbetçi eczaneler (seed veya API)
- [x] P1 — Haberler ve belediye duyuruları (RSS veya seed)
- [x] P1 — Yol durumu: Sakaltutan, Kızıldağ, Kemah yolu (seed)
- [x] P2 — Etkinlikler, pazar günleri
- [x] P2 — Namaz vakitleri
- [x] P2 — Toplu taşıma saatleri (seed, sonraki sefer hesaplanır)

**Asistan için veri fonksiyonları**
- [x] P0 — `src/lib/data/` altındaki fonksiyonlar saf olacak, JSON döndürecek; asistan bunları araç olarak kullanacak (Flutter'da: `mobile/lib/data/tools.dart`, + `getAnnouncements`, `getTransit`, `getPrayerTimes`):
  - `getWeather`
  - `getAirQuality`
  - `getEarthquakes`
  - `getOutages`
  - `getPharmacies`
  - `getRoads`
  - `getNews`
  - `getEvents`

---

## 2. İzzet — İhbar kısmı

**Bildirim formu**
- [ ] P0 — Bildirim formu: tür (ihbar / arıza / yardım), kategori, açıklama, fotoğraf, konum
- [ ] P0 — Konum: GPS + haritadan nokta seçme (Leaflet)
- [ ] P0 — Fotoğrafı Firebase Storage'a yükleme
- [ ] P0 — `reports` koleksiyonuna yazma (veri sözleşmesine uygun)

**Yapay zekâ**
- [ ] P0 — AI sınıflandırma çağrısı: fotoğraf + metin → kategori, aciliyet (1-5), birim. Fonksiyonu Temel `src/lib/ai/` altında sağlar.
- [ ] P1 — AI çalışmazsa kural tabanlı yedek sınıflandırma

**Takip ve listeler**
- [ ] P0 — "Bildirimlerim" ekranı: durum takibi (alındı / işlemde / çözüldü), canlı güncelleme
- [ ] P1 — Yakındaki bildirimler haritası
- [ ] P1 — Aynı yerdeki benzer bildirimleri birleştirme ("Bu sorunu 5 kişi daha bildirdi" + destekle butonu)

**Yardım talepleri**
- [ ] P1 — Yardım talebi + gönüllü eşleştirme. Örnek: yaşlıya market alışverişi, kar küreme.
- [ ] P2 — Çözülen bildirim için "önce / sonra" fotoğrafı

---

## 3. Musa — Acil durum kısmı (kriz modu)

**Kriz modu ve ana ekran**
- [ ] P0 — `cityState.mode === "crisis"` olunca uygulama dönüşür:
  - Kırmızı tema
  - Ana sayfa yerine kriz ekranı
  - Menü değişir
- [ ] P0 — "Güvendeyim" / "Yardım lazım" butonları → `safetyChecks` koleksiyonu

**Toplanma alanları ve ihtiyaçlar**
- [ ] P0 — En yakın toplanma alanı: harita + mesafe + yol tarifi linki
- [ ] P0 — Acil ihtiyaç bildirimi: enkaz, yaralı, su, barınma, ilaç → `reports` (type: "acil")

**Yakınlar ve rehber**
- [ ] P1 — Yakınlarım listesi: yakınların güvende olup olmadığını görme
- [ ] P1 — Deprem anı rehberi: çök-kapan-tutun, enkaz altındaysan ne yapmalı (çevrimdışı çalışan statik içerik)
- [ ] P1 — Acil numaralar (112, AFAD, itfaiye), tek dokunuşla arama
- [ ] P2 — Düdük/fener butonu (ekranı beyaz yanıp söndürme + ses)
- [ ] P2 — Çevrimdışı önbellek (toplanma alanları)

---

## 4. Temel — Web paneli + LLM asistan

**Web paneli (`/panel`)**
- [ ] P0 — Bildirim haritası + liste: aciliyete göre sıralı, filtreler
- [ ] P0 — Bildirim durumunu değiştirme (alındı → işlemde → çözüldü)
- [ ] P0 — **Kriz modu aç/kapat butonu** (`cityState/current` belgesine yazar)
- [ ] P0 — Kriz görünümü:
  - `safetyChecks` ısı haritası
  - Güvende / yardım bekleyen sayıları
  - Acil talep kuyruğu
- [ ] P1 — Duyuru yayınlama (`announcements`)
- [ ] P1 — İstatistikler: kategori dağılımı, mahalle bazlı yoğunluk, ortalama çözüm süresi

**LLM asistan (`src/features/assistant/` + `src/lib/ai/`)**
- [ ] P0 — Sohbet arayüzü
- [ ] P0 — Gemini + function calling. Araçlar:
  - Emircan'ın veri fonksiyonları
  - `getReports`
  - `getAssemblyPoints`
- [ ] P0 — Kriz modunda system prompt değişir: asistan kriz rehberi olur
- [ ] P0 — İhbar sınıflandırma fonksiyonu (İzzet için): görsel + metin → `{ category, urgency, department }`
- [ ] P1 — Hazır soru önerileri. Örnek: "Bugün Kemah yoluna çıkılır mı?", "Mahallemde kesinti var mı?"
- [ ] P1 — Kriz modunda acil taleplerin AI ile triyajı
- [ ] P2 — Sesli soru (Web Speech API)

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
- [ ] P0 — Son push 22:00'den önce

**Sunum (10 dakika, soru-cevap dahil)**
- [ ] P0 — Demo senaryosu: günlük kullanım → ihbar → panelden kriz modu → uygulama dönüşür → asistan kriz rehberi olur
- [ ] P0 — Sunum slaytları: problem, çözüm, mimari, gelecek vizyonu
- [ ] P0 — Demo provası
