# CanMobil

CanMobil — Erzincan şehir uygulaması (Flutter). Paket adı: `sehir_asistan`.

## Geliştirme ortamı

Bu proje için Flutter **3.47.5** / Dart **3.13.4** kullanılır.
`flutter --version` ile etkin SDK'yı kontrol edin. SDK yolu Windows'ta
`C:\src\flutter` ise PATH girdisi `C:\src\flutter\bin` olmalıdır.

```powershell
cd mobile
flutter pub get
dart analyze
flutter test
```

Android emülatörü açıkken, bilgisayardaki Spring sunucusuna bağlanarak çalıştırma:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

Web üzerinden önizleme:

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
```

Android SDK lisansları eksikse `flutter doctor --android-licenses` komutuyla
inceleyip kabul edin. Ortam kontrolü için `flutter doctor -v` kullanın.

Windows'ta Android derlemesini Türkçe karakter içermeyen bir yoldan başlatın.
Bu bilgisayarda `C:\src\canmobil-workspace` proje klasörüne bir bağlantıdır;
aynı dosyaları kullanır. Emülatörle çalıştırmak için:

```powershell
cd C:\src\canmobil-workspace\mobile
flutter emulators --launch Nexus_5X_API_35
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8080
```
