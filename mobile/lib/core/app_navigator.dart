import 'package:flutter/foundation.dart';

/// Alt menüdeki sekmeler.
enum AppTab { home, assistant, report, emergency }

/// Uygulama içi yönlendirme isteği (ör. asistanın "Hava durumuna git" butonu).
///
/// İsteyen taraf [open] çağırır. Kabuk sekmeyi [takeTab] ile, hedef ekran bölümü
/// [takeSection] ile, form ön bilgisini [takePrefill] ile alır.
/// Her istek bir kez alınır, sonra silinir.
class AppNavigator extends ChangeNotifier {
  AppTab? _tab;
  AppTab? _sectionTab;
  String? _section;
  AppTab? _prefillTab;
  Map<String, dynamic>? _prefill;

  void open(AppTab tab, {String? section, Map<String, dynamic>? prefill}) {
    _tab = tab;
    _sectionTab = section == null ? null : tab;
    _section = section;
    _prefillTab = prefill == null ? null : tab;
    _prefill = prefill;
    notifyListeners();
  }

  AppTab? takeTab() {
    final t = _tab;
    _tab = null;
    return t;
  }

  /// Yalnızca [tab] için bırakılmış bölüm isteğini verir.
  String? takeSection(AppTab tab) {
    if (_sectionTab != tab) return null;
    final s = _section;
    _section = null;
    _sectionTab = null;
    return s;
  }

  /// Yalnızca [tab] için bırakılmış form ön bilgisini verir
  /// (ör. asistanın hazırladığı ihbar: `{type, category, description}`).
  Map<String, dynamic>? takePrefill(AppTab tab) {
    if (_prefillTab != tab) return null;
    final p = _prefill;
    _prefill = null;
    _prefillTab = null;
    return p;
  }
}
