import 'dart:async';

import 'package:flutter/widgets.dart';

import 'api_client.dart';

/// Kriz modunu sunucudan takip eder (API sözleşmesi: `GET /api/city-mode`).
///
/// Panel (Temel) kriz modunu açınca uygulama en geç [interval] içinde kriz görünümüne geçer.
/// - Uygulama arka plandayken yoklama durur, öne gelince hemen tekrar yoklar.
/// - Yalnızca sunucudaki değer DEĞİŞİNCE [onChange] çağrılır; böylece Ayarlar'daki
///   "kriz önizleme" anahtarı her 5 saniyede bir ezilmez.
/// - Sunucuya ulaşılamazsa sessizce bekler (uygulama yerel verilerle çalışmaya devam eder).
class CityModeSync with WidgetsBindingObserver {
  CityModeSync({
    required this.api,
    required this.onChange,
    this.interval = const Duration(seconds: 5),
  });

  final ApiClient api;

  /// crisis: sunucu "CRISIS" diyor mu; message: panelin yazdığı kriz mesajı.
  final void Function(bool crisis, String? message) onChange;
  final Duration interval;

  /// Son yoklamada sunucuya ulaşıldı mı? (null: henüz denenmedi). Ayarlar ekranı gösterir.
  final ValueNotifier<bool?> reachable = ValueNotifier<bool?>(null);

  Timer? _timer;
  String? _lastKey;
  bool _busy = false;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
  }

  /// Sunucu adresi değişince: eski değeri unut ve hemen yokla.
  void reset() {
    _lastKey = null;
    reachable.value = null;
    if (_started) unawaited(poll());
  }

  void _resume() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => poll());
    unawaited(poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started) return;
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> poll() async {
    if (_busy) return;
    _busy = true;
    try {
      final json = await api.get(
        '/api/city-mode',
        timeout: const Duration(seconds: 4),
      );
      reachable.value = true;
      if (json is! Map) return;
      final crisis = '${json['mode']}'.toUpperCase() == 'CRISIS';
      final raw = json['message'];
      final message = raw is String && raw.trim().isNotEmpty
          ? raw.trim()
          : null;
      final key = '$crisis|$message';
      if (key != _lastKey) {
        _lastKey = key;
        onChange(crisis, message);
      }
    } on ApiException {
      reachable.value = false;
    } finally {
      _busy = false;
    }
  }
}

/// Uygulama açılışında cihazı sunucuya kaydeder (`POST /api/devices`).
/// FCM henüz yok; token boş gider. Hata olursa sessizce geçer.
Future<void> registerDevice(ApiClient api) async {
  try {
    await api.post('/api/devices', {'deviceId': api.config.deviceId});
  } on ApiException {
    // sunucu kapalı olabilir: önemli değil, bir sonraki açılışta tekrar denenir
  }
}
