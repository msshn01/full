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

## Mobil uygulama (Android)

Mobil uygulama, aynı React kodunun Capacitor ile Android'e paketlenmiş hâlidir. Gerekenler: Android Studio (Android SDK) ve JDK 21.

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

**Yapay zekâ araçları**
- [Claude](https://claude.ai) (Anthropic) — kodlama asistanı olarak kullanıldı
