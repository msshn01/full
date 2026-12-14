import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Şehrin modu. Veri sözleşmesindeki `cityState/current.mode` ile aynı.
/// Panel (Temel) bu alanı yazar; Firebase bağlanınca [AppState.setCityMode]
/// Firestore'u dinleyen koddan çağrılacak.
enum CityMode { normal, crisis }

/// Yazı boyutu seçenekleri (uygulama içi). Telefonun kendi yazı ayarıyla çarpılır.
enum TextSizeOption {
  normal('Normal', 1.0),
  large('Büyük', 1.2),
  extraLarge('Çok büyük', 1.4);

  const TextSizeOption(this.label, this.scale);
  final String label;
  final double scale;
}

/// Uygulama genelindeki durum: şehir modu + kullanıcının yazı boyutu tercihi.
class AppState extends ChangeNotifier {
  static const _textSizeKey = 'text_size';

  CityMode _cityMode = CityMode.normal;
  String? _crisisMessage;
  TextSizeOption _textSize = TextSizeOption.normal;
  SharedPreferences? _prefs;

  CityMode get cityMode => _cityMode;
  bool get isCrisis => _cityMode == CityMode.crisis;
  String? get crisisMessage => _crisisMessage;
  TextSizeOption get textSize => _textSize;

  /// Kayıtlı tercihleri yükler. Hata olursa varsayılanlarla devam eder (demo çökmesin).
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final saved = _prefs?.getString(_textSizeKey);
      _textSize = TextSizeOption.values.firstWhere(
        (o) => o.name == saved,
        orElse: () => TextSizeOption.normal,
      );
    } catch (_) {
      _textSize = TextSizeOption.normal;
    }
    notifyListeners();
  }

  void setTextSize(TextSizeOption option) {
    if (_textSize == option) return;
    _textSize = option;
    _prefs?.setString(_textSizeKey, option.name);
    notifyListeners();
  }

  void setCityMode(CityMode mode, {String? message}) {
    if (_cityMode == mode && _crisisMessage == message) return;
    _cityMode = mode;
    _crisisMessage = message;
    notifyListeners();
  }
}
