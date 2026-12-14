/// Basit süreli önbellek: aynı veriyi kart da asistan da isterse tek istek atılır.
class TimedCache<T> {
  TimedCache(this.ttl);

  final Duration ttl;
  T? _value;
  DateTime? _at;
  Future<T>? _pending;

  Future<T> get(Future<T> Function() load, {bool forceRefresh = false}) {
    final fresh = _value != null && _at != null && DateTime.now().difference(_at!) < ttl;
    if (fresh && !forceRefresh) return Future.value(_value as T);
    if (_pending != null) return _pending!;
    _pending = load().then((v) {
      _value = v;
      _at = DateTime.now();
      return v;
    }).whenComplete(() => _pending = null);
    return _pending!;
  }
}
