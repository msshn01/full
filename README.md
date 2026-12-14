# ŞehirAsistan Erzincan

bonanza-soft — Hackathon'26 (GDG on Campus EBYÜ) akıllı şehir projesi.

Erzincan için tek bir şehir uygulaması: günlük bilgiler, yapay zekâ asistanı, ihbar ve deprem anında kriz moduna dönüşen acil durum bölümü. Belediye ve AFAD için ayrıca bir web paneli var.

> "Her gün kullandığınız şehir uygulaması, deprem anında hayat kurtaran uygulamaya dönüşür."

## Kurulum

```bash
npm install
cp .env.example .env.local   # anahtarları .env.local'e yaz
npm run dev                  # http://localhost:5173  (vatandaş uygulaması)
                             # http://localhost:5173/panel (belediye/AFAD paneli)
```

## Mobil uygulama (Flutter) — `mobile/`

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

## Web'in Android paketi (Capacitor)

React web uygulamasının Capacitor ile Android'e paketlenmiş hâli. Gerekenler: Android Studio (Android SDK) ve JDK 21.

```bash
npm run android:sync   # web'i derler ve android/ projesine kopyalar
npm run android:open   # Android Studio'da açar (emülatör veya telefonda çalıştırmak için)
npm run android:apk    # debug APK üretir → android/app/build/outputs/apk/debug/app-debug.apk
```

Kodda değişiklik yaptıktan sonra telefonda görmek için `npm run android:sync` yeterli.

**Telefonda canlı yenileme (önerilen geliştirme yolu):** Telefonda Geliştirici seçenekleri → USB hata ayıklama açık olsun, telefonu USB ile bağla.

```bash
npm run dev            # 1. terminal: geliştirme sunucusu (port 5173)
npm run android:live   # 2. terminal: uygulamayı telefona kurar, kaydettiğin her değişiklik anında telefonda görünür
```

**Mobil ayarlar:**
- Dikey ekran kilitli. Konum ve kamera izinleri tanımlı: `navigator.geolocation` ve `<input type="file" accept="image/*" capture>` uygulamada doğrudan çalışır, Android izni kendisi sorar.
- Çentik/saat çubuğu/alt gezinme çubuğu için `pt-safe`, `pb-safe`, `px-safe` sınıflarını kullan (bkz. `src/index.css`).

## Kullanılan Kaynaklar

Hackathon kuralı gereği kullanılan tüm dış kaynaklar burada listelenir.

**Kütüphaneler ve araçlar**
- [Vite](https://vite.dev) — geliştirme sunucusu ve derleme
- [React](https://react.dev) — arayüz
- [TypeScript](https://www.typescriptlang.org) — tip güvenliği
- [Tailwind CSS](https://tailwindcss.com) — stil
- [React Router](https://reactrouter.com) — sayfa yönlendirme
- [Lucide](https://lucide.dev) — simgeler
- [Capacitor](https://capacitorjs.com) — React uygulamasını Android uygulamasına paketleme
- [oxlint](https://oxc.rs) — kod denetimi
- [Flutter](https://flutter.dev) ve [Dart](https://dart.dev) — mobil uygulama
- Dart paketleri: [shared_preferences](https://pub.dev/packages/shared_preferences) (yazı boyutu tercihi), [http](https://pub.dev/packages/http) (veri istekleri), [url_launcher](https://pub.dev/packages/url_launcher) (arama, harita, link), [xml](https://pub.dev/packages/xml) (RSS okuma), flutter_localizations (Türkçe arayüz)
- [Material Icons](https://fonts.google.com/icons) — mobil simgeler

**Veri kaynakları (API'ler)**
- [Open-Meteo](https://open-meteo.com) — hava durumu ve [hava kalitesi](https://open-meteo.com/en/docs/air-quality-api) (anahtarsız, CC BY 4.0)
- [AFAD Deprem API](https://deprem.afad.gov.tr) — son depremler
- [Aladhan API](https://aladhan.com/prayer-times-api) — namaz vakitleri (Diyanet hesaplama yöntemi)
- [Haberler.com Erzincan RSS](https://rss.haberler.com/rss.asp?kategori=erzincan) — ana sayfadaki kayan haber şeridi: başlık, link, özet ve haber fotoğrafı
- [Google Haberler RSS](https://news.google.com) — Erzincan haber başlıkları, ilk kaynak yanıt vermezse yedek (yalnızca başlık ve link)
- [e-Devlet TİTCK nöbetçi eczane sorgulama](https://www.turkiye.gov.tr/saglik-titck-nobetci-eczane-sorgulama) — resmî güncel liste bağlantısı
- [OpenStreetMap](https://www.openstreetmap.org) — haritada gösterme bağlantısı

**Yapay zekâ araçları**
- [Claude](https://claude.ai) (Anthropic) — kodlama asistanı olarak kullanıldı
