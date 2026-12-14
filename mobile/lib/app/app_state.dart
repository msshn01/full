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

/// Engelli modu: kişi birden fazlasını seçebilir. Uygulama seçime göre değişir.
enum DisabilityKind {
  vision('Görme', 'Çok büyük yazı, yüksek kontrast, kriz uyarısı sesli okunur'),
  hearing('İşitme', 'Kriz uyarısı güçlü titreşim ve yanıp sönen ekranla gelir'),
  motor(
    'Bedensel / hareket',
    'Büyük butonlar, YARDIM İSTE tek dokunuşla gider',
  );

  const DisabilityKind(this.label, this.description);
  final String label;
  final String description;
}

/// Erzincan merkez mahalleleri (ayarlar ve acil durum profili için).
const erzincanNeighborhoods = <String>[
  'Atatürk Mahallesi',
  'Bahçelievler Mahallesi',
  'Başbağlar Mahallesi',
  'Cumhuriyet Mahallesi',
  'Ergenekon Mahallesi',
  'Fatih Mahallesi',
  'Hocabey Mahallesi',
  'İnönü Mahallesi',
  'İzzetpaşa Mahallesi',
  'Karaağaç Mahallesi',
  'Kızılay Mahallesi',
  'Mimar Sinan Mahallesi',
  'Taksim Mahallesi',
  'Yavuz Selim Mahallesi',
  'Yunus Emre Mahallesi',
];

/// Kan grubu seçenekleri (acil durum profili için).
const bloodTypes = <String>[
  'A Rh+',
  'A Rh-',
  'B Rh+',
  'B Rh-',
  'AB Rh+',
  'AB Rh-',
  '0 Rh+',
  '0 Rh-',
];

/// Kayıtlı kullanıcı. Şimdilik telefonda saklanır; Firebase bağlanınca
/// acil durum ve ihbar bildirimleriyle eşleştirilecek.
class UserProfile {
  const UserProfile({required this.name, required this.phone});

  final String name;
  final String phone; // 10 rakam, başında 0 yok (ör. 5321234567)

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

/// Acil durum yakını bilgisi.
class EmergencyContact {
  const EmergencyContact({required this.name, required this.phone});

  final String name;
  final String phone; // 10 rakam, başında 0 yok
}

/// Uygulama genelindeki durum: şehir modu, yazı boyutu, kullanıcı profili,
/// acil durum bilgileri ve bildirim tercihleri.
class AppState extends ChangeNotifier {
  static const _textSizeKey = 'text_size';
  static const _nameKey = 'user_name';
  static const _phoneKey = 'user_phone';
  static const _skippedKey = 'register_skipped';
  static const _seenAnnouncementsKey = 'seen_announcements';
  static const _neighborhoodKey = 'user_neighborhood';
  static const _bloodTypeKey = 'user_blood_type';
  static const _iceNameKey = 'ice_name';
  static const _icePhoneKey = 'ice_phone';
  static const _notifyQuakesKey = 'notify_quakes';
  static const _notifyWeatherKey = 'notify_weather';
  static const _notifyOutagesKey = 'notify_outages';
  static const _disabilitiesKey = 'disabilities';
  static const _disabilityNoteKey = 'disability_note';

  CityMode _cityMode = CityMode.normal;
  String? _crisisMessage;
  TextSizeOption _textSize = TextSizeOption.normal;
  SharedPreferences? _prefs;
  UserProfile? _user;
  bool _skippedRegister = false;

  String? _neighborhood;
  String? _bloodType;
  EmergencyContact? _emergencyContact;
  bool _notifyQuakes = true;
  bool _notifyWeather = true;
  bool _notifyOutages = true;
  Set<DisabilityKind> _disabilities = {};
  String _disabilityNote = '';

  // Ana sayfa uyarıları "bir kez" gösterilir:
  // - Önceki açılışlarda gösterilmiş duyurular bir daha çıkmaz (acil duyurular hariç).
  // - Kapatılan uyarı bu oturumda bir daha çıkmaz (kategori değişince geri gelmez).
  Set<String> _announcementsSeenBefore = {};
  final Set<String> _shownThisSession = {};
  final Set<String> _dismissedAlerts = {};

  CityMode get cityMode => _cityMode;
  bool get isCrisis => _cityMode == CityMode.crisis;
  String? get crisisMessage => _crisisMessage;
  TextSizeOption get textSize => _textSize;
  UserProfile? get user => _user;

  String? get neighborhood => _neighborhood;
  String? get bloodType => _bloodType;
  EmergencyContact? get emergencyContact => _emergencyContact;
  bool get notifyQuakes => _notifyQuakes;
  bool get notifyWeather => _notifyWeather;
  bool get notifyOutages => _notifyOutages;

  /// Engelli modu: seçilen durumlar (boşsa mod kapalı).
  Set<DisabilityKind> get disabilities => Set.unmodifiable(_disabilities);
  bool get accessibleMode => _disabilities.isNotEmpty;
  bool hasDisability(DisabilityKind kind) => _disabilities.contains(kind);

  /// Kurtarıcıya giden kısa not (ör. "tekerlekli sandalye"). SOS notu boşsa bu gider.
  String get disabilityNote => _disabilityNote;

  /// Kayıt ekranı geçildi mi (kayıt olundu ya da "şimdilik atla" denildi).
  bool get pastRegister => _user != null || _skippedRegister;

  /// Profilin acil durum için ne kadar hazır olduğunu yüzde olarak döner (0..1).
  double get profileCompleteness {
    var score = 0;
    if (_user != null) score += 2;
    if (_neighborhood != null) score += 1;
    if (_bloodType != null) score += 1;
    if (_emergencyContact != null) score += 1;
    return score / 5;
  }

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
      if (name != null && phone != null) {
        _user = UserProfile(name: name, phone: phone);
      }
      _skippedRegister = _prefs?.getBool(_skippedKey) ?? false;
      _announcementsSeenBefore =
          (_prefs?.getStringList(_seenAnnouncementsKey) ?? const <String>[])
              .toSet();

      _neighborhood = _prefs?.getString(_neighborhoodKey);
      _bloodType = _prefs?.getString(_bloodTypeKey);
      final iceName = _prefs?.getString(_iceNameKey);
      final icePhone = _prefs?.getString(_icePhoneKey);
      if (iceName != null &&
          icePhone != null &&
          iceName.isNotEmpty &&
          icePhone.isNotEmpty) {
        _emergencyContact = EmergencyContact(name: iceName, phone: icePhone);
      }
      _notifyQuakes = _prefs?.getBool(_notifyQuakesKey) ?? true;
      _notifyWeather = _prefs?.getBool(_notifyWeatherKey) ?? true;
      _notifyOutages = _prefs?.getBool(_notifyOutagesKey) ?? true;
      final kinds = _prefs?.getStringList(_disabilitiesKey) ?? const <String>[];
      _disabilities = {
        for (final k in DisabilityKind.values)
          if (kinds.contains(k.name)) k,
      };
      _disabilityNote = _prefs?.getString(_disabilityNoteKey) ?? '';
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

  void setDisability(DisabilityKind kind, bool on) {
    final changed = on ? _disabilities.add(kind) : _disabilities.remove(kind);
    if (!changed) return;
    _prefs?.setStringList(_disabilitiesKey, [
      for (final k in _disabilities) k.name,
    ]);
    notifyListeners();
  }

  void setDisabilityNote(String note) {
    final value = note.trim();
    if (value == _disabilityNote) return;
    _disabilityNote = value;
    _prefs?.setString(_disabilityNoteKey, value);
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

  void setNeighborhood(String? value) {
    _neighborhood = value;
    if (value == null) {
      _prefs?.remove(_neighborhoodKey);
    } else {
      _prefs?.setString(_neighborhoodKey, value);
    }
    notifyListeners();
  }

  void setBloodType(String? value) {
    _bloodType = value;
    if (value == null) {
      _prefs?.remove(_bloodTypeKey);
    } else {
      _prefs?.setString(_bloodTypeKey, value);
    }
    notifyListeners();
  }

  void setEmergencyContact(EmergencyContact? contact) {
    _emergencyContact = contact;
    if (contact == null) {
      _prefs?.remove(_iceNameKey);
      _prefs?.remove(_icePhoneKey);
    } else {
      _prefs?.setString(_iceNameKey, contact.name);
      _prefs?.setString(_icePhoneKey, contact.phone);
    }
    notifyListeners();
  }

  void setNotifyQuakes(bool value) {
    if (_notifyQuakes == value) return;
    _notifyQuakes = value;
    _prefs?.setBool(_notifyQuakesKey, value);
    notifyListeners();
  }

  void setNotifyWeather(bool value) {
    if (_notifyWeather == value) return;
    _notifyWeather = value;
    _prefs?.setBool(_notifyWeatherKey, value);
    notifyListeners();
  }

  void setNotifyOutages(bool value) {
    if (_notifyOutages == value) return;
    _notifyOutages = value;
    _prefs?.setBool(_notifyOutagesKey, value);
    notifyListeners();
  }

  /// Bu duyuru/uyarı ana sayfada gösterilebilir mi?
  bool canShowAlert(String key, {bool urgent = false}) {
    if (urgent) return true; // acil duyuru her zaman görünür, kapatılamaz
    if (_dismissedAlerts.contains(key)) return false;
    return !_announcementsSeenBefore.contains(key);
  }

  /// Duyuru ekranda gösterildi: sonraki açılışlarda bir daha çıkmaz.
  void markAlertShown(String key) {
    if (!_shownThisSession.add(key)) return;
    final all = {..._announcementsSeenBefore, ..._shownThisSession}.toList();
    // Liste sınırsız büyümesin.
    _prefs?.setStringList(
      _seenAnnouncementsKey,
      all.length > 200 ? all.sublist(all.length - 200) : all,
    );
  }

  /// Kullanıcı uyarıyı kapattı: bu oturumda da bir daha çıkmaz.
  void dismissAlert(String key) {
    _dismissedAlerts.add(key);
    markAlertShown(key);
    notifyListeners();
  }

  /// Kayıt bilgilerini siler ve kayıt ekranına döner.
  void signOut() {
    _user = null;
    _skippedRegister = false;
    _neighborhood = null;
    _bloodType = null;
    _emergencyContact = null;
    _prefs?.remove(_nameKey);
    _prefs?.remove(_phoneKey);
    _prefs?.remove(_skippedKey);
    _prefs?.remove(_neighborhoodKey);
    // Yeni kayıtta uyarılar yine birer kez gösterilsin.
    _prefs?.remove(_seenAnnouncementsKey);
    _announcementsSeenBefore = {};
    _shownThisSession.clear();
    _dismissedAlerts.clear();
    _prefs?.remove(_bloodTypeKey);
    _prefs?.remove(_iceNameKey);
    _prefs?.remove(_icePhoneKey);
    notifyListeners();
  }

  void setCityMode(CityMode mode, {String? message}) {
    if (_cityMode == mode && _crisisMessage == message) return;
    _cityMode = mode;
    _crisisMessage = message;
    notifyListeners();
  }
}
