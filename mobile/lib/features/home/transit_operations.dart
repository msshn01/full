import 'dart:async';
import 'package:flutter/material.dart';

/// Public, aggregate projection of panel simulations. Never represents a real bus dispatch.
class TransitOperations extends StatefulWidget {
  const TransitOperations({super.key, required this.load});
  final Future<dynamic> Function(bool demo) load;
  @override
  State<TransitOperations> createState() => _TransitOperationsState();
}

class _TransitOperationsState extends State<TransitOperations> {
  bool _demo = false, _loading = false;
  String? _error;
  List<Map<String, dynamic>> _stops = [];
  Timer? _timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
      _load();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final data = await widget.load(_demo);
      if (!mounted) return;
      setState(() {
        _stops = ((data as Map)['stops'] as List? ?? [])
            .map((s) => Map<String, dynamic>.from(s as Map))
            .toList();
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Sefer simülasyonu bilgisi alınamadı.';
          _stops = [];
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final approved = _stops.where((s) => s['status'] == 'APPROVED').toList();
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: const Icon(Icons.auto_graph),
      title: const Text('Akıllı ulaşım · simülasyon'),
      subtitle: Text(approved.isEmpty
          ? 'Durak yoğunluğu ve ek sefer önizlemesi'
          : '${approved.length} ek sefer simülasyonu onaylandı'),
      children: [
        const Text(
            'Araçlar ve varış süreleri örnektir. Bu bölüm gerçek sefer duyurusu değildir.'),
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Panel sunum senaryosunu göster'),
            value: _demo,
            onChanged: _loading
                ? null
                : (v) {
                    setState(() {
                      _demo = v;
                      _stops = [];
                    });
                    _load();
                  }),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Text(_error!),
        for (final stop in _stops)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(stop['status'] == 'APPROVED'
                  ? Icons.directions_bus
                  : Icons.people_outline),
              title: Text('${stop['name']}'),
              subtitle: Text(stop['status'] == 'APPROVED'
                  ? 'SİMÜLASYON: Ek sefer planlandı · başlangıçtan ${stop['extraEta']} dk sonra örnek varış'
                  : 'Bekleyen: ${stop['waiting'] ?? 'Güncel sayım yok'} · ${stop['countSource'] == 'DEMO' ? 'Sentetik sayım' : stop['countSource'] == 'VIDEO' ? 'Video sayımı' : stop['countSource'] == 'CAMERA' ? 'Kamera sayımı' : stop['countSource'] == 'MANUAL' ? 'Elle sayım' : 'Sayım bekleniyor'}')),
      ],
    );
  }
}
