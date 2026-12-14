import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';

/// Engelli modu için ses ve titreşim. Hiçbir koşulda hata fırlatmaz
/// (eklenti yoksa, testte ya da telefonda Türkçe ses yoksa sessizce geçer).
class Assistive {
  Assistive._();

  static FlutterTts? _tts;

  /// Testler gerçek eklenti yerine bunları kullanır.
  static Future<void> Function(String text)? debugSay;
  static Future<void> Function(List<int> pattern)? debugVibrate;

  /// Metni telefonun Türkçe sesiyle okur (görme engelliler).
  static Future<void> say(String text) async {
    final override = debugSay;
    if (override != null) return override(text);
    try {
      final tts = _tts ??= FlutterTts();
      await tts.setLanguage('tr-TR');
      await tts.setSpeechRate(0.45);
      await tts.stop();
      await tts.speak(text);
    } catch (_) {}
  }

  /// Kriz uyarısı: uzun ve tekrar eden, sesi duymayanın fark edeceği titreşim.
  static const crisisPattern = [0, 900, 300, 900, 300, 900, 300, 1500];

  /// Ekip yolda / önemli bilgi: kısa, ayırt edilebilir desen.
  static const noticePattern = [0, 250, 150, 250, 150, 600];

  static Future<void> vibrate(List<int> pattern) async {
    final override = debugVibrate;
    if (override != null) return override(pattern);
    try {
      if (await Vibration.hasVibrator()) {
        await Vibration.vibrate(pattern: pattern);
        return;
      }
    } catch (_) {}
    // Eklenti yoksa en azından sistem titreşimi.
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
