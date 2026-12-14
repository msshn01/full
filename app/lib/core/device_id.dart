import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Hesap sistemi yok: ilk açılışta bir UUID üretilir ve saklanır.
/// Her istekte `X-Device-Id` başlığıyla gönderilir (bkz. ApiClient).
class DeviceId {
  DeviceId._();

  static const _key = 'device_id';
  static String? _cached;

  static Future<String> get() async {
    if (_cached != null) return _cached!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_key);
    if (id == null) {
      id = const Uuid().v4();
      await prefs.setString(_key, id);
    }
    _cached = id;
    return id;
  }
}
