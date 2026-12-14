import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'config.dart';
import 'models/city_state.dart';

/// Şehrin modunu (NORMAL / CRISIS) 5 saniyede bir sunucudan yoklar.
/// Ekranlar dinler:  `context.watch<CityModeService>().isCrisis`
/// FCM eklendiğinde push gelince `refresh()` çağrılır.
class CityModeService extends ChangeNotifier {
  CityModeService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;
  Timer? _timer;

  CityState _state = CityState.initial;
  CityState get state => _state;
  bool get isCrisis => _state.isCrisis;

  /// Sunucuya ulaşılamıyorsa true (ekranda "çevrimdışı" göstermek için).
  bool offline = false;

  void start() {
    refresh();
    _timer ??= Timer.periodic(AppConfig.cityModePollInterval, (_) => refresh());
  }

  Future<void> refresh() async {
    try {
      final json = await _client.get('/api/city-mode') as Map<String, dynamic>;
      final next = CityState.fromJson(json);
      final changed = next.mode != _state.mode || next.message != _state.message || offline;
      _state = next;
      offline = false;
      if (changed) notifyListeners();
    } catch (e) {
      // Sunucu yoksa son bilinen mod korunur; demo çökmez.
      if (!offline) {
        offline = true;
        notifyListeners();
      }
      debugPrint('CityModeService: $e');
    }
  }

  /// Sadece panel kullanır (PUT /api/city-mode, X-Admin-Key gerekir).
  Future<void> change(CityMode mode, {String? message}) async {
    final json = await ApiClient.admin.put('/api/city-mode', {'mode': mode.api, 'message': message})
        as Map<String, dynamic>;
    _state = CityState.fromJson(json);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
