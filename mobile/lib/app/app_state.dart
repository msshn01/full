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

/// Kayıtlı kullanıcı. Şimdilik yalnızca telefonda saklanır;
/// sunucu (Spring) hazır olunca kayıt oraya da gönderilecek.
class UserProfile {
  const UserProfile({required this.name, required this.phone});

  final String name;
  final String phone; // 10 rakam, başında 0 yok (ör. 5321234567)

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

/// Uygulama genelindeki durum: şehir modu, yazı boyutu tercihi ve kullanıcı kaydı.
class AppState extends ChangeNotifier {
  static const _textSizeKey = 'text_size';
  static const _nameKey = 'user_name';
  static const _phoneKey = 'user_phone';
  static const _skippedKey = 'register_skipped';

  CityMode _cityMode = CityMode.normal;
  String? _crisisMessage;
  TextSizeOption _textSize = TextSizeOption.normal;
  SharedPreferences? _prefs;
  UserProfile? _user;
  bool _skippedRegister = false;

  CityMode get cityMode => _cityMode;
  bool get isCrisis => _cityMode == CityMode.crisis;
  String? get crisisMessage => _crisisMessage;
  TextSizeOption get textSize => _textSize;
  UserProfile? get user => _user;

  /// Kayıt ekranı geçildi mi (kayıt olundu ya da "şimdilik atla" denildi).
  bool get pastRegister => _user != null || _skippedRegister;

  /// Kayıtlı tercihleri yükler. Hata olursa varsayılanlarla devam eder (demo çökmesin).
  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final saved = _prefs?.getString(_textSizeKey);
      _textSize = TextSizeOption.values.firstWhere(
        (o) => o.name == saved,
        orElse: () => TextSizeOption.normal,
      );
      final name = _prefs?.getString(_nameKey);
      final phone = _prefs?.getString(_phoneKey);
      if (name != null && phone != null) _user = UserProfile(name: name, phone: phone);
      _skippedRegister = _prefs?.getBool(_skippedKey) ?? false;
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

  void register(UserProfile profile) {
    _user = profile;
    _prefs?.setString(_nameKey, profile.name);
    _prefs?.setString(_phoneKey, profile.phone);
    _prefs?.remove(_skippedKey);
    notifyListeners();
  }

  void skipRegister() {
    _skippedRegister = true;
    _prefs?.setBool(_skippedKey, true);
    notifyListeners();
  }

  /// Kayıt bilgilerini siler ve kayıt ekranına döner.
  void signOut() {
    _user = null;
    _skippedRegister = false;
    _prefs?.remove(_nameKey);
    _prefs?.remove(_phoneKey);
    _prefs?.remove(_skippedKey);
    notifyListeners();
  }

  void setCityMode(CityMode mode, {String? message}) {
    if (_cityMode == mode && _crisisMessage == message) return;
    _cityMode = mode;
    _crisisMessage = message;
    notifyListeners();
  }
}
