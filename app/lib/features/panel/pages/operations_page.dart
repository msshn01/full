import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../../../core/api_client.dart';
import '../ui/city_map.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

typedef OperationsLoader = Future<Map<String, dynamic>> Function(bool demo);
typedef OperationsAction = Future<void> Function(
    String path, Map<String, dynamic> body);

/// Four decision-support workflows sharing explicit provenance and a repeatable demo.
class OperationsPage extends StatefulWidget {
  const OperationsPage(
      {super.key, this.loader, this.action, this.showMap = true});
  final OperationsLoader? loader;
  final OperationsAction? action;
  final bool showMap;
  @override
  State<OperationsPage> createState() => _OperationsPageState();
}

class _OperationsPageState extends State<OperationsPage> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _demo = false, _loading = false, _busy = false, _playing = false;
  int _tab = 0, _minute = 0, _generation = 0;
  String _selected = 'university';
  Timer? _poll, _playback;
  static const _base = '/api/panel/operations';

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_busy && !_playing) _load(quiet: true);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _playback?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (_loading) return;
    final generation = _generation;
    setState(() => _loading = true);
    try {
      final data = widget.loader != null
          ? await widget.loader!(_demo)
          : Map<String, dynamic>.from(
              await ApiClient.admin.get(_base, query: {'demo': _demo}));
      if (mounted && generation == _generation) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() => _error =
            'Veriler yenilenemedi. Sunucu bağlantısını ve panel anahtarını kontrol edin. Görünen önceki veriler güncel olmayabilir.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send(String path, Map<String, dynamic> body) async {
    if (widget.action != null) {
      await widget.action!(path, body);
    } else {
      await ApiClient.admin.post(path, body);
    }
  }

  Future<void> _act(String path, Map<String, dynamic> body,
      {bool? mode}) async {
    if (_busy || _loading) return;
    setState(() => _busy = true);
    try {
      await _send(path, body);
      if (!mounted) return;
      if (mode != null) {
        _stopPlayback();
        setState(() {
          _demo = mode;
          _data = null;
          _minute = 0;
          _generation++;
        });
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is ApiException
                ? e.message
                : 'İşlem tamamlanamadı. Bağlantıyı kontrol edip tekrar deneyin.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _stopPlayback() {
    _playback?.cancel();
    _playing = false;
  }

  void _play() {
    if (_playing) {
      setState(_stopPlayback);
      return;
    }
    setState(() {
      _playing = true;
      if (_minute == 30) _minute = 0;
    });
    _playback = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (!mounted) return;
      setState(() {
        _minute++;
        if (_minute >= 30) _stopPlayback();
      });
    });
  }

  static List<Map<String, dynamic>> _rows(dynamic value) =>
      (value as List? ?? [])
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
  static Map<String, dynamic> _map(dynamic value) =>
      Map<String, dynamic>.from(value as Map? ?? {});
  static double _number(dynamic value) => (value as num?)?.toDouble() ?? 0;
  static String _time(dynamic value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '—';
    final local = date.toUtc().add(const Duration(hours: 3));
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}:${local.second.toString().padLeft(2, '0')} (TR)';
  }

  @override
  Widget build(BuildContext context) {
    final disabled = _busy || _loading;
    return ListView(padding: const EdgeInsets.all(24), children: [
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 20,
          runSpacing: 12,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Akıllı operasyonlar',
                  style: Theme.of(context).textTheme.headlineSmall),
              const Text('Algıla • Gerekçeyi incele • Müdahaleyi karşılaştır'),
            ]),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: disabled ? null : () => _load(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Yenile')),
              FilledButton.icon(
                  onPressed: disabled
                      ? null
                      : () => _act('$_base/demo/reset', {}, mode: true),
                  icon: const Icon(Icons.science_outlined),
                  label: Text(_demo
                      ? 'Senaryoyu sıfırla'
                      : 'Sunum senaryosunu başlat')),
              if (_demo)
                OutlinedButton(
                    onPressed: disabled
                        ? null
                        : () {
                            _stopPlayback();
                            setState(() {
                              _demo = false;
                              _data = null;
                              _minute = 0;
                              _generation++;
                            });
                            _load();
                          },
                    child: const Text('Mevcut kayıtlara dön')),
            ]),
          ]),
      const SizedBox(height: 16),
      _notice(
          _demo
              ? 'SUNUM SENARYOSU · Sentetik yol, ihbar ve kapasite verileri. Gerçek sefer veya saha görevi oluşturulmaz.'
              : 'MEVCUT KAYITLAR · Yol ve ihbarlar dijital ikizden alınır. Ulaşım filosu ve sefer planı her zaman simülasyondur.',
          _demo ? Pt.indigo : Pt.accent),
      if (_error != null)
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _notice(_error!, Pt.danger)),
      if (_loading) const LinearProgressIndicator(),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (index, label) in [
          'Ulaşım ve ek sefer',
          'Tuzlama öncelikleri',
          'Toplanma kapasitesi',
          'Tekrarlayan sorunlar'
        ].indexed)
          ChoiceChip(
              label: Text(label),
              selected: _tab == index,
              onSelected: (_) => setState(() => _tab = index)),
      ]),
      const SizedBox(height: 16),
      if (_data != null) ...[
        Text('Son hesaplama: ${_time(_data!['generatedAt'])}',
            style: const TextStyle(color: Pt.ink3)),
        const SizedBox(height: 10),
        switch (_tab) {
          0 => _transit(),
          1 => _salting(),
          2 => _assembly(),
          _ => _incidents()
        },
        const SizedBox(height: 16),
        ...(_data!['notes'] as List? ?? []).map((n) => Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Text('• $n',
                style: const TextStyle(color: Pt.ink2, fontSize: 12)))),
      ] else if (!_loading)
        const Surface(
            child: Text(
                'Veri alınamadı. Sunucu çalıştıktan sonra Yenile düğmesini kullanın.')),
    ]);
  }

  Widget _transit() {
    final transit = _map(_data!['transit']);
    final stops = _rows(transit['stops']);
    if (stops.isEmpty) {
      return const Surface(child: Text('Durak verisi bulunamadı.'));
    }
    final stop = stops.firstWhere((s) => s['id'] == _selected,
        orElse: () => stops.first);
    final forecast = _map(stop['forecast']);
    final timeline = _rows(forecast['timeline']);
    final point = timeline.isEmpty
        ? <String, dynamic>{}
        : timeline[_minute.clamp(0, timeline.length - 1)];
    final approved = stop['status'] == 'APPROVED';
    final buses = _rows(transit['buses']);
    final selectedBus =
        buses.where((b) => b['id'] == stop['busId']).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
          spacing: 10,
          runSpacing: 10,
          children: stops
              .map((s) => ChoiceChip(
                    label: Text('${s['name']} · ${s['waiting'] ?? '?'} kişi'),
                    selected: s['id'] == stop['id'],
                    onSelected: (_) => setState(() {
                      _selected = '${s['id']}';
                      _minute = 0;
                      _stopPlayback();
                    }),
                  ))
              .toList()),
      const SizedBox(height: 14),
      PanelCard(
          title: '${stop['name']}',
          subtitle:
              '${stop['line']} · Sayım: ${_source(stop['countSource'])} · ${_time(stop['observedAt'])}',
          trailing: Chip(label: Text(_status(stop['status']))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 12, runSpacing: 12, children: [
              _metric('Bekleyen', '${stop['waiting'] ?? 'Bilinmiyor'}', Pt.ink),
              _metric('İlk araçta boş yer', '${stop['regularSeats']} (örnek)',
                  Pt.accent),
              _metric(
                  'Kapasite açığı',
                  stop['waiting'] == null
                      ? 'Bilinmiyor'
                      : '${stop['capacityGap']} kişi',
                  Pt.danger),
            ]),
            const SizedBox(height: 12),
            ..._reasons(stop['reasons']),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: [
              FilledButton.icon(
                  onPressed: _busy ||
                          _loading ||
                          _error != null ||
                          stop['status'] != 'PROPOSED'
                      ? null
                      : () async {
                          _stopPlayback();
                          setState(() => _minute = 0);
                          await _act('$_base/transit/approve', {
                            'stopId': stop['id'],
                            'busId': stop['busId'],
                            'demo': _demo
                          });
                        },
                  icon: const Icon(Icons.directions_bus),
                  label: Text(approved
                      ? 'Simülasyon seferi onaylandı'
                      : 'Ek seferi simülasyonda onayla')),
              if (!_demo)
                OutlinedButton(
                    onPressed: _busy || _loading
                        ? null
                        : () => _editCount(stop['id'], area: false),
                    child: const Text('Durak sayımı gir')),
              if (!_demo)
                TextButton(
                    onPressed: _busy || _loading
                        ? null
                        : () => _act('$_base/transit/reset', {}),
                    child: const Text('Sefer simülasyonunu sıfırla')),
            ]),
            if (approved)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _notice(
                      'Vatandaş önizlemesi: Ek sefer planlandı · ${stop['extraEta']} dakika örnek varış · SİMÜLASYON',
                      Pt.success)),
          ])),
      const SizedBox(height: 16),
      if (timeline.isNotEmpty)
        PanelCard(
            title: 'Aynı talep, iki senaryo',
            subtitle: approved
                ? 'Onaylanan ek seferin 30 dakikalık simülasyonu'
                : 'Ek sefer verilirse ne olur? Onay öncesi karşılaştırma',
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    _metric('$_minute. dk · ek sefersiz kuyruk',
                        '${point['withoutExtra']} kişi', Pt.danger),
                    _metric('$_minute. dk · ek seferli kuyruk',
                        '${point['withExtra']} kişi', Pt.success),
                    _metric(
                        '30 dk · biriken ort. bekleme',
                        '${forecast['averageWaitWithout']} → ${forecast['averageWaitWith']} dk',
                        Pt.indigo),
                  ]),
                  const SizedBox(height: 18),
                  SizedBox(
                      height: 180,
                      child: CustomPaint(
                          painter: QueueChartPainter(timeline, _minute))),
                  const Text(
                      'Kırmızı: ek sefersiz  •  Yeşil: ek seferli  •  Yatay eksen: 0–30 dakika',
                      style: TextStyle(color: Pt.ink2)),
                  Row(children: [
                    IconButton(
                        onPressed: _play,
                        tooltip: _playing ? 'Duraklat' : 'Simülasyonu oynat',
                        icon: Icon(_playing ? Icons.pause : Icons.play_arrow)),
                    Expanded(
                        child: Slider(
                            value: _minute.toDouble(),
                            max: 30,
                            divisions: 30,
                            label: '$_minute dakika',
                            onChanged: (v) => setState(() {
                                  _stopPlayback();
                                  _minute = v.round();
                                }))),
                    Text('$_minute / 30 dk'),
                  ]),
                  Text(
                      'Toplam talep: ${forecast['demand']} · Taşınan: ${forecast['servedWithout']} → ${forecast['servedWith']} · '
                      'Birikmiş bekleme: ${forecast['passengerMinutesWithout']} → ${forecast['passengerMinutesWith']} yolcu-dakika'),
                ])),
      if (widget.showMap) ...[
        const SizedBox(height: 16),
        SizedBox(
            height: 290,
            child: CityMap(
                focus: LatLng(_number(stop['lat']), _number(stop['lng'])),
                pins: [
                  for (final s in stops)
                    MapPin(
                        lat: _number(s['lat']),
                        lng: _number(s['lng']),
                        color: _number(s['capacityGap']) > 0
                            ? Pt.danger
                            : Pt.success,
                        size: 22,
                        tooltip: '${s['name']} · ${s['waiting'] ?? '?'} kişi'),
                  if (selectedBus != null) _busPin(selectedBus, stop, approved),
                ])),
        const SizedBox(height: 6),
        const Text(
            'Haritadaki araç hareketi şematiktir; gerçek yol rotası ve GPS verisi değildir.',
            style: TextStyle(color: Pt.ink3)),
      ],
      const SizedBox(height: 12),
      Wrap(
          spacing: 10,
          children: buses
              .map((b) => Chip(
                  avatar: const Icon(Icons.directions_bus, size: 18),
                  label: Text(
                      '${b['id']} · ${b['seats']} koltuk · ${b['assignedStop'] == null ? 'Boş / şoför uygun' : 'Atandı: ${b['assignedStop']}'}')))
              .toList()),
      ..._reasons(transit['notes']),
    ]);
  }

  MapPin _busPin(
      Map<String, dynamic> bus, Map<String, dynamic> stop, bool approved) {
    final eta = math.max(1, _number(stop['extraEta']));
    final progress = approved ? (_minute / eta).clamp(0.0, 1.0) : 0.0;
    return MapPin(
        lat: _number(bus['lat']) +
            (_number(stop['lat']) - _number(bus['lat'])) * progress,
        lng: _number(bus['lng']) +
            (_number(stop['lng']) - _number(bus['lng'])) * progress,
        color: Pt.accent,
        square: true,
        size: 25,
        tooltip: '${bus['id']} · simülasyon aracı');
  }

  Widget _salting() {
    final tasks = _rows(_data!['salting']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _notice(
          'Öncelik puanı: buz/kar durumu + ana yol + yoğunluk + yakın ihbarlar. Kapalı yollar otomatik tuzlama listesine alınmaz.',
          Pt.accent),
      const SizedBox(height: 12),
      if (tasks.isEmpty)
        const Surface(
            child:
                Text('Mevcut veride tuzlama önceliği üreten yol bulunamadı.')),
      for (final (i, task) in tasks.indexed)
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PanelCard(
              title: '${i + 1}. ${task['name']}',
              subtitle:
                  '${_condition(task['condition'])} · ${task['lengthMeters']} metre yol parçası',
              trailing: Chip(label: Text('${task['priority']} / 100')),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _reasons(task['reasons'])),
            )),
    ]);
  }

  Widget _assembly() {
    final plan = _map(_data!['assembly']);
    final areas = _rows(plan['areas']), transfers = _rows(plan['transfers']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _notice(
          'Saha sayımı 30 dakika geçerlidir. Öneriler yetkili incelemesi içindir; güvenli yürüyüş rotası olarak kullanılamaz.',
          Pt.warning),
      const SizedBox(height: 12),
      if (areas.isEmpty)
        const Surface(child: Text('Kayıtlı toplanma alanı bulunamadı.')),
      for (final area in areas)
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PanelCard(
              title: '${area['name']}',
              subtitle: 'Son sayım: ${_time(area['observedAt'])}',
              trailing: OutlinedButton(
                  onPressed: _busy || _loading
                      ? null
                      : () => _editCount(area['id'], area: true),
                  child: const Text('Saha sayımı gir')),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        '${area['people'] ?? 'Bilinmiyor'} kişi / ${area['capacity'] ?? 'Bilinmiyor'} kapasite · ${_status(area['status'])}'),
                    const SizedBox(height: 8),
                    if (area['people'] != null && _number(area['capacity']) > 0)
                      LinearProgressIndicator(
                          value: (_number(area['people']) /
                                  _number(area['capacity']))
                              .clamp(0.0, 1.0),
                          color: area['status'] == 'OVERFLOW'
                              ? Pt.danger
                              : Pt.success),
                  ]),
            )),
      PanelCard(
          title: 'Kapasiteye göre alternatif alan önerileri',
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (transfers.isEmpty)
              const Text(
                  'Uygun transfer önerisi yok. Eksik sayımları ve saha koşullarını kontrol edin.'),
            for (final t in transfers)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${t['fromName']} → ${t['toName']} · ${t['people']} kişi',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                            '${t['distanceMeters']} m kuş uçuşu · ${t['note']}'),
                      ])),
            Text(
                'Alternatif kapasite bulunamayan: ${plan['unassigned'] ?? 0} kişi',
                style: const TextStyle(color: Pt.danger)),
          ])),
      const SizedBox(height: 12),
      ..._reasons(plan['notes']),
    ]);
  }

  Widget _incidents() {
    final incidents = _rows(_data!['incidents']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _notice(
          'Son 30 gün · Aynı kategori · İlk kayda 250 m yakınlık · En az 3 kayıt. Farklı günlerde bildirim varsa tekrarlayan sorun adayıdır.',
          Pt.accent),
      const SizedBox(height: 12),
      if (incidents.isEmpty)
        const Surface(
            child: Text('Bu ölçütlere uyan ihbar kümesi bulunamadı.')),
      for (final incident in incidents)
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PanelCard(
                title: _category(incident['category']),
                subtitle: incident['recurring'] == true
                    ? 'Tekrarlayan sorun adayı'
                    : 'Aynı gün bildirim yoğunluğu',
                trailing: Chip(label: Text('${incident['priority']} / 100')),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${incident['count']} ihbar · ${incident['openCount']} açık · ${incident['distinctDays']} farklı gün',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text('${incident['recommendation']}'),
                      ..._reasons(incident['reasons']),
                      SelectableText(
                          'Kayıtlar: ${(_rowsOrValues(incident['reportIds'])).join(', ')}',
                          style: const TextStyle(color: Pt.ink3)),
                    ]))),
    ]);
  }

  static List<dynamic> _rowsOrValues(dynamic value) => value as List? ?? [];
  Future<void> _editCount(dynamic id, {required bool area}) async {
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    final value = await showDialog<int>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(area
                  ? 'Toplanma alanı saha sayımı'
                  : 'Durakta bekleyen kişi sayısı'),
              content: Form(
                  key: form,
                  child: TextFormField(
                      controller: controller,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Kişi sayısı'),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 0 || n > (area ? 100000 : 1000)
                            ? 'Geçerli bir kişi sayısı girin.'
                            : null;
                      })),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('İptal')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate()) {
                        Navigator.pop(context, int.parse(controller.text));
                      }
                    },
                    child: const Text('Sayımı kaydet'))
              ],
            ));
    // Dialog reverse animation can still access its controller during this frame.
    Future<void>.delayed(const Duration(seconds: 1), controller.dispose);
    if (value == null || !mounted) return;
    await _act(
        '$_base/${area ? 'assembly' : 'transit'}/count',
        area
            ? {'areaId': id, 'people': value, 'demo': _demo}
            : {
                'stopId': id,
                'people': value,
                'source': 'MANUAL',
                'observedAt': DateTime.now().toUtc().toIso8601String()
              });
  }

  static String _source(dynamic v) => switch (v) {
        'DEMO' => 'Sentetik',
        'CAMERA' => 'Kamera',
        'VIDEO' => 'Kayıtlı video',
        'MANUAL' => 'Elle sayım',
        _ => 'Yok'
      };
  static String _status(dynamic v) => switch (v) {
        'APPROVED' => 'Simülasyon onaylandı',
        'PROPOSED' => 'Ek sefer önerisi',
        'NO_DATA' => 'Sayım bekleniyor',
        'NO_VEHICLE' => 'Boş araç yok',
        'ROAD_BLOCKED' => 'Yol incelemesi gerekiyor',
        'BALANCED' => 'İlk araç kapasitesi yeterli',
        'UNKNOWN' => 'Doluluk bilinmiyor',
        'OVERFLOW' => 'Kapasite aşıldı',
        'FULL' => 'Dolu',
        'AVAILABLE' => 'Boş kapasite var',
        _ => '$v',
      };
  static String _condition(dynamic v) => switch (v) {
        'ICE' => 'Buzlu · yetkili işareti',
        'ICE_REPORTED' => 'Buzlanma bildirildi · doğrulanmadı',
        'UNKNOWN' => 'Bilinmiyor',
        'SNOW' => 'Karlı',
        'ICE_RISK' => 'Buzlanma riski',
        _ => '$v'
      };
  static String _category(dynamic v) => switch (v) {
        'SU_KANALIZASYON' => 'Su ve kanalizasyon',
        'KAR_BUZLANMA' => 'Kar ve buzlanma',
        'ALTYAPI_YOL' => 'Yol ve altyapı',
        _ => '$v'
      };
  static List<Widget> _reasons(dynamic reasons) => (reasons as List? ?? [])
      .map((r) => Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text('• $r', style: const TextStyle(color: Pt.ink2))))
      .toList();
  static Widget _notice(String text, Color color) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          border: Border.all(color: color.withValues(alpha: .25)),
          borderRadius: BorderRadius.circular(12)),
      child: Text(text,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)));
  static Widget _metric(String title, String value, Color color) => Container(
      width: 240,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: Pt.ink2)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.w700, color: color))
      ]));
}

class QueueChartPainter extends CustomPainter {
  QueueChartPainter(this.points, this.minute);
  final List<Map<String, dynamic>> points;
  final int minute;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final maxValue = points.fold<double>(
        1,
        (v, p) => math.max(
            v,
            math.max((p['withoutExtra'] as num).toDouble(),
                (p['withExtra'] as num).toDouble())));
    final height = size.height - 24, width = size.width - 40;
    for (var i = 0; i <= 4; i++) {
      final y = height * i / 4;
      canvas.drawLine(
          Offset(36, y), Offset(size.width, y), Paint()..color = Pt.border);
      final label = TextPainter(
          text: TextSpan(
              text: '${(maxValue * (1 - i / 4)).round()}',
              style: const TextStyle(fontSize: 10, color: Pt.ink3)),
          textDirection: TextDirection.ltr)
        ..layout();
      label.paint(canvas, Offset(0, y));
    }
    for (final entry
        in {'withoutExtra': Pt.danger, 'withExtra': Pt.success}.entries) {
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final x = 36 + width * (points[i]['minute'] as num) / 30;
        final y = height * (1 - (points[i][entry.key] as num) / maxValue);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = entry.value
            ..strokeWidth = 3
            ..style = PaintingStyle.stroke);
    }
    final x = 36 + width * minute / 30;
    canvas.drawLine(
        Offset(x, 0),
        Offset(x, height),
        Paint()
          ..color = Pt.accent
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(covariant QueueChartPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.minute != minute;
}
