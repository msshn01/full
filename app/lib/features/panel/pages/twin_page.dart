import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/api_client.dart';
import '../../../core/models/categories.dart';
import '../data/twin_models.dart';
import '../ui/city_map.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'twin_marks.dart';
import 'twin_quake.dart';
import 'twin_timeline.dart';

/// Yol katmanında ne gösterilsin.
enum _RoadLayer { condition, traffic }

/// Haritada seçili şey: yol ya da mahalle.
typedef _Selection = ({String kind, String id});

/// Dijital ikiz: Erzincan'ın anlık durumu tek haritada. Yollar (buz / kar / ıslak ya da tahmini trafik),
/// mahalle risk alanları, ihbarlar, yardım bekleyenler ve toplanma alanları. Her renk gerekçesiyle açıklanır.
class TwinPage extends StatefulWidget {
  const TwinPage({super.key, this.client});

  final ApiClient? client;

  @override
  State<TwinPage> createState() => _TwinPageState();
}

class _TwinPageState extends State<TwinPage> {
  static const _refresh = Duration(seconds: 30);

  late final ApiClient _client = widget.client ?? ApiClient.admin;
  Timer? _timer;

  TwinSnapshot? _twin;
  bool _loading = true;
  String? _error;
  DateTime? _updated;

  _RoadLayer _layer = _RoadLayer.condition;
  bool _showAreas = true;
  bool _showPins = true;
  _Selection? _selected;

  /// false: canlı ikiz, true: deprem senaryosu.
  bool _quakeMode = false;

  // ---- geçmişi oynatma
  /// null: canlı; değilse gösterilen geçmiş an.
  DateTime? _at;
  TwinTimeline? _timeline;
  int _rangeHours = 24;
  Timer? _playTimer;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadTimeline();
    _timer = Timer.periodic(_refresh, (_) {
      // Geçmiş gösterilirken ekran yerinde kalsın; sadece canlıda yenilenir.
      if (_at == null) {
        _load();
        _loadTimeline();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _playTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadTimeline() async {
    try {
      final json = await _client.get('/api/panel/twin/timeline',
          query: {'hours': '$_rangeHours'}) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _timeline = TwinTimeline.fromJson(json));
    } catch (_) {
      // Zaman çizelgesi yoksa çubuk "yükleniyor" der; ikiz yine çalışır.
    }
  }

  /// Geçmiş bir ana git (null: canlı).
  Future<void> _seek(DateTime? at) async {
    setState(() => _at = at);
    await _load();
  }

  void _togglePlay() {
    if (_playTimer != null) {
      _stopPlay();
      return;
    }
    final t = _timeline;
    if (t == null) return;
    // Canlıdaysa ya da sona geldiyse baştan başla.
    if (_at == null ||
        !_at!.isBefore(t.to.subtract(Duration(minutes: t.bucketMinutes)))) {
      _seek(t.from);
    }
    setState(() {
      _playTimer =
          Timer.periodic(const Duration(milliseconds: 1200), (_) => _step());
    });
  }

  void _stopPlay() {
    _playTimer?.cancel();
    setState(() => _playTimer = null);
  }

  Future<void> _step() async {
    final t = _timeline;
    if (t == null || _fetching) return;
    final next = (_at ?? t.from).add(Duration(minutes: t.bucketMinutes));
    if (!next.isBefore(t.to)) {
      _stopPlay();
      await _seek(null);
      return;
    }
    await _seek(next);
  }

  Future<void> _load() async {
    _fetching = true;
    try {
      final at = _at;
      final json = await _client.get('/api/panel/twin',
              query: at == null ? null : {'at': at.toUtc().toIso8601String()})
          as Map<String, dynamic>;
      final twin = TwinSnapshot.fromJson(json);
      if (!mounted || at != _at) {
        return; // Bu arada başka ana geçildiyse eski cevabı at.
      }
      setState(() {
        _twin = twin;
        _error = null;
        _loading = false;
        _updated = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // Son başarılı görüntü ekranda kalır; sadece uyarı gösterilir.
        _error = e is ApiException
            ? 'Veri alınamadı (${e.statusCode}). Önceki görüntü güncel değildir.'
            : 'Sunucuya ulaşılamadı. Önceki görüntü güncel değildir.';
      });
    } finally {
      _fetching = false;
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
        child: _content(context),
      );

  Widget _content(BuildContext context) {
    final twin = _twin;
    if (_loading && twin == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    final header = PageHeader(
      title: 'Dijital ikiz · prototip',
      subtitle: _quakeMode
          ? 'Doğrulanmamış temsili deprem senaryosu; bina dayanıklılığı değerlendirmesi yapılmaz.'
          : 'Erzincan\'ın veriyle güncellenen görünümü: yollar, trafik ve operasyon öncelikleri. Her renk tıklanınca gerekçesini gösterir.',
      actions: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
                value: false,
                label: Text('Güncel kayıtlar'),
                icon: Icon(Icons.sensors, size: 16)),
            ButtonSegment(
                value: true,
                label: Text('Deprem senaryosu'),
                icon: Icon(Icons.vibration, size: 16)),
          ],
          selected: {_quakeMode},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _quakeMode = s.first),
        ),
        const SizedBox(width: 12),
        if (_updated != null && !_quakeMode && _at == null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('Güncellendi ${formatTime(_updated!)}',
                style: const TextStyle(fontSize: 12, color: Pt.ink3)),
          ),
        if (!_quakeMode)
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 17),
            label: const Text('Yenile'),
          ),
      ],
    );

    if (twin == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: Pt.gap),
          Expanded(
            child: Surface(
              child: EmptyState(
                icon: Icons.cloud_off_outlined,
                text:
                    '${_error ?? 'Veri yok.'}\nDijital ikiz sunucudaki yol ve mahalle verisiyle çalışır. '
                    'Supabase yoksa yerel demo sunucusunu açın (server/tools/twin/README.md).',
                action: FilledButton(
                    onPressed: _load, child: const Text('Tekrar dene')),
              ),
            ),
          ),
        ],
      );
    }

    if (_quakeMode) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: Pt.gap),
          Expanded(child: QuakeView(twin: twin, client: _client)),
        ],
      );
    }

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 980;
      final side = SizedBox(
          width: wide ? 340 : double.infinity, child: _sidePanel(twin));
      final map = _mapCard(twin);
      // Sayfa kayar; harita + yan panel ekran boyuna yakın yükseklik alır (küçük ekranda ezilmesin).
      final bodyHeight = wide ? math.max(c.maxHeight - 90, 560.0) : 1000.0;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            if (_error != null) ...[
              const SizedBox(height: 10),
              _Notice(
                  text:
                      '$_error Son başarılı görüntü gösteriliyor; güncel kabul etmeyin.',
                  color: Pt.warning),
            ],
            const SizedBox(height: Pt.gap),
            TwinTimelineBar(
              timeline: _timeline,
              at: _at,
              playing: _playTimer != null,
              rangeHours: _rangeHours,
              onSeek: (at) {
                _stopPlay();
                _seek(at);
              },
              onPlayPause: _togglePlay,
              onRange: (h) {
                _stopPlay();
                setState(() => _rangeHours = h);
                _loadTimeline();
                _seek(null);
              },
              onLive: () {
                _stopPlay();
                _seek(null);
              },
            ),
            const SizedBox(height: Pt.gap),
            _kpis(twin),
            const SizedBox(height: Pt.gap),
            SizedBox(
              height: bodyHeight,
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: map),
                        const SizedBox(width: Pt.gap),
                        side
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 3, child: map),
                        const SizedBox(height: Pt.gap),
                        Expanded(flex: 2, child: side)
                      ],
                    ),
            ),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------- KPI

  Widget _kpis(TwinSnapshot t) {
    final w = t.weather;
    final s = t.summary;
    final markedIce = t.roads.where((r) => r.condition == 'ICE').length;
    final reportedIce =
        t.roads.where((r) => r.condition == 'ICE_REPORTED').length;
    final unknownRoads = t.roads.where((r) => r.condition == 'UNKNOWN').length;
    final weatherValue =
        w.airTempC == null ? '—' : '${w.airTempC!.toStringAsFixed(1)}°C';
    final weatherHint = [
      if (w.surfaceTempC != null)
        'model yüzeyi ${w.surfaceTempC!.toStringAsFixed(1)}°C',
      if (w.humidity != null) 'nem %${w.humidity}',
      if ((w.snow6hCm ?? 0) > 0)
        'Son 6 tam saatte ${w.snow6hCm} cm kar'
      else if ((w.precip6hMm ?? 0) > 0)
        'Son 6 tam saatte ${w.precip6hMm} mm',
    ].join(' · ');
    final tiles = [
      KpiTile(
        label: 'Buzlu / riskli yol',
        value: '${s.icyRoads}',
        hint:
            '$markedIce yetkili işareti · $reportedIce ihbar · $unknownRoads bilinmiyor',
        tone: s.icyRoads > 0 ? _Colors.ice : null,
        icon: Icons.ac_unit,
      ),
      KpiTile(
        label: 'Yoğun trafik (tahmini)',
        value: '${s.heavyTrafficRoads}',
        hint: s.closedRoads > 0
            ? '${s.closedRoads} yol belediyece kapatıldı'
            : 'Yoğun ya da tıkalı yol parçası',
        tone: s.heavyTrafficRoads > 0 ? _Colors.heavy : null,
        icon: Icons.traffic_outlined,
      ),
      KpiTile(
        label: 'Yüksek öncelikli mahalle',
        value: '${s.highRiskNeighborhoods}',
        hint: '${t.neighborhoods.length} mahalle izleniyor',
        tone: s.highRiskNeighborhoods > 0 ? Pt.danger : Pt.success,
        icon: Icons.warning_amber_rounded,
      ),
      KpiTile(
        label: 'Yardım bekleyen',
        value: '${s.needHelp}',
        hint: '${s.safe} kişi güvende · ${s.openReports} açık ihbar',
        tone: s.needHelp > 0 ? Pt.danger : null,
        icon: Icons.sos_outlined,
      ),
      KpiTile(
        label: w.source == 'DEMO' ? 'Hava (demo senaryosu)' : 'Hava',
        value: weatherValue,
        hint: !w.usable
            ? switch (w.source) {
                'STALE' => 'Hava kaydı eski; hesaba katılmadı',
                'HISTORY_UNAVAILABLE' => 'Geçmiş hava arşivi yok',
                _ => 'Hava verisi eksik / bilinmiyor'
              }
            : '$weatherHint${w.observedAt == null ? '' : ' · Veri zamanı ${formatTime(w.observedAt!.toLocal())}'}',
        icon: Icons.thermostat_outlined,
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: Pt.gap),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------- Harita

  Widget _mapCard(TwinSnapshot t) {
    final sel = _selected;
    final focus = switch (sel) {
      (kind: 'hood', id: final id) =>
        t.neighborhoods.where((n) => n.id == id).firstOrNull?.center,
      _ => null,
    };

    final roads = [...t.roads]
      ..sort((a, b) => _roadRank(a).compareTo(_roadRank(b)));
    final lines = [
      for (final r in roads)
        if (r.points.length >= 2)
          _line(r, sel?.kind == 'road' && sel?.id == r.id),
    ];
    final areas = !_showAreas
        ? const <MapArea>[]
        : [
            for (final n in t.neighborhoods)
              MapArea(
                id: n.id,
                polygons: n.polygons,
                fill: _riskColor(n.riskLevel)
                    .withValues(alpha: n.riskLevel == 'LOW' ? 0.05 : 0.22),
                border: _riskColor(n.riskLevel)
                    .withValues(alpha: n.riskLevel == 'LOW' ? 0.35 : 0.7),
                selected: sel?.kind == 'hood' && sel?.id == n.id,
              ),
          ];
    final pins = !_showPins
        ? const <MapPin>[]
        : [
            for (final a in t.assemblyPoints)
              MapPin(
                lat: a.point.latitude,
                lng: a.point.longitude,
                color: Pt.success,
                square: true,
                size: 12,
                tooltip:
                    '${a.name}${a.capacity == null ? '' : ' · ${a.capacity} kişi'}',
              ),
            for (final r in t.reports)
              MapPin(
                lat: r.point.latitude,
                lng: r.point.longitude,
                color: Pt.urgency(r.urgency),
                size: 11,
                tooltip:
                    '${ReportCategories.label(r.category)} · aciliyet ${r.urgency}\n${r.description}',
              ),
            for (final h in t.helpPoints)
              MapPin(
                lat: h.point.latitude,
                lng: h.point.longitude,
                color: Pt.danger,
                size: 13,
                tooltip:
                    'Yardım bekliyor: ${h.needs.isEmpty ? '—' : h.needs.map(ReportCategories.label).join(', ')}',
              ),
          ];

    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: _layer == _RoadLayer.condition
              ? const [
                  LegendItem(color: Pt.ink3, label: 'Bilinmiyor', line: true),
                  LegendItem(
                      color: _Colors.normal,
                      label: 'Modelde olumsuz koşul yok',
                      line: true),
                  LegendItem(color: _Colors.wet, label: 'Islak', line: true),
                  LegendItem(color: _Colors.snow, label: 'Karlı', line: true),
                  LegendItem(
                      color: _Colors.iceRisk,
                      label: 'Buzlanma riski',
                      line: true),
                  LegendItem(
                      color: Pt.warning, label: 'Buzlanma ihbarı', line: true),
                  LegendItem(
                      color: _Colors.ice, label: 'Buzlu (yetkili)', line: true),
                  LegendItem(
                      color: _Colors.closed,
                      label: 'Kapalı (belediye)',
                      line: true),
                ]
              : const [
                  LegendItem(color: Pt.ink3, label: 'Bilinmiyor', line: true),
                  LegendItem(color: _Colors.free, label: 'Akıcı', line: true),
                  LegendItem(
                      color: _Colors.moderate, label: 'Orta', line: true),
                  LegendItem(color: _Colors.heavy, label: 'Yoğun', line: true),
                  LegendItem(color: _Colors.jam, label: 'Tıkalı', line: true),
                  LegendItem(
                      color: _Colors.closed,
                      label: 'Kapalı (belediye)',
                      line: true),
                ],
        ),
        if (_showPins) ...[
          const SizedBox(height: 5),
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LegendItem(color: Pt.danger, label: 'Yardım bekleyen'),
              LegendItem(color: Pt.warning, label: 'İhbar (renk = aciliyet)'),
              LegendItem(
                  color: Pt.success, label: 'Toplanma alanı', square: true),
            ],
          ),
        ],
      ],
    );

    return PanelCard(
      title: _layer == _RoadLayer.condition
          ? 'Yol durumu'
          : 'Trafik yoğunluğu (tahmini)',
      subtitle: _layer == _RoadLayer.condition
          ? 'Hava (Open-Meteo) + vatandaşların buzlanma ihbarları'
          : 'Saat, yol sınıfı, hava, trafik ihbarları ve kriz modundan tahmin',
      expandChild: true,
      trailing: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SegmentedButton<_RoadLayer>(
            segments: const [
              ButtonSegment(
                  value: _RoadLayer.condition,
                  label: Text('Yol durumu'),
                  icon: Icon(Icons.ac_unit, size: 16)),
              ButtonSegment(
                  value: _RoadLayer.traffic,
                  label: Text('Trafik'),
                  icon: Icon(Icons.traffic_outlined, size: 16)),
            ],
            selected: {_layer},
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelectionChanged: (s) => setState(() => _layer = s.first),
          ),
          FilterChip(
            label: const Text('Operasyon önceliği'),
            selected: _showAreas,
            onSelected: (v) => setState(() => _showAreas = v),
            visualDensity: VisualDensity.compact,
          ),
          FilterChip(
            label: const Text('Noktalar'),
            selected: _showPins,
            onSelected: (v) => setState(() => _showPins = v),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      child: CityMap(
        pins: pins,
        lines: lines,
        areas: areas,
        focus: focus,
        zoom: 13.4,
        legend: legend,
        onLineTap: (id) => setState(() => _selected = (kind: 'road', id: id)),
        onAreaTap: (id) => setState(() => _selected = (kind: 'hood', id: id)),
        onEmptyTap: () => setState(() => _selected = null),
      ),
    );
  }

  /// Önemli yollar üstte çizilsin.
  int _roadRank(TwinRoad r) {
    final cls = switch (r.roadClass) {
      'trunk' => 3,
      'primary' => 2,
      'secondary' => 1,
      _ => 0
    };
    final state = _layer == _RoadLayer.condition
        ? switch (r.condition) {
            'CLOSED' => 5,
            'ICE' || 'ICE_REPORTED' => 4,
            'ICE_RISK' => 3,
            'SNOW' => 2,
            'WET' => 1,
            _ => 0
          }
        : switch (r.traffic) {
            'CLOSED' => 4,
            'JAM' => 3,
            'HEAVY' => 2,
            'MODERATE' => 1,
            _ => 0
          };
    return state * 10 + cls;
  }

  MapLine _line(TwinRoad r, bool selected) {
    final width = switch (r.roadClass) {
      'trunk' || 'primary' => 5.0,
      'secondary' => 4.0,
      _ => 3.0
    };
    if (r.condition == 'CLOSED') {
      // Kapalı yol iki katmanda da aynı: koyu kırmızı kesikli.
      return MapLine(
          id: r.id,
          points: r.points,
          color: _Colors.closed,
          width: width + 1.5,
          casing: Colors.white,
          dashed: true,
          selected: selected);
    }
    if (_layer == _RoadLayer.traffic) {
      return MapLine(
          id: r.id,
          points: r.points,
          color: _trafficColor(r.traffic),
          width: width,
          selected: selected);
    }
    return switch (r.condition) {
      'ICE' => MapLine(
          id: r.id,
          points: r.points,
          color: _Colors.ice,
          width: width + 1.5,
          casing: _Colors.iceCasing,
          selected: selected),
      'ICE_RISK' => MapLine(
          id: r.id,
          points: r.points,
          color: _Colors.iceRisk,
          width: width,
          casing: _Colors.iceCasing,
          dashed: true,
          selected: selected),
      'SNOW' => MapLine(
          id: r.id,
          points: r.points,
          color: _Colors.snow,
          width: width + 1,
          casing: _Colors.snowCasing,
          selected: selected),
      'WET' => MapLine(
          id: r.id,
          points: r.points,
          color: _Colors.wet,
          width: width,
          selected: selected),
      'NORMAL' => MapLine(
          id: r.id,
          points: r.points,
          color: _Colors.normal,
          width: width - 1,
          selected: selected),
      'ICE_REPORTED' => MapLine(
          id: r.id,
          points: r.points,
          color: Pt.warning,
          width: width,
          dashed: true,
          selected: selected),
      _ => MapLine(
          id: r.id,
          points: r.points,
          color: Pt.ink3,
          width: width,
          dashed: true,
          selected: selected),
    };
  }

  // ---------------------------------------------------------------- Yan panel

  Widget _sidePanel(TwinSnapshot t) {
    final sel = _selected;
    if (sel != null && sel.kind == 'road') {
      final road = t.roads.where((r) => r.id == sel.id).firstOrNull;
      if (road != null) return _roadDetail(road);
    }
    if (sel != null && sel.kind == 'hood') {
      final hood = t.neighborhoods.where((n) => n.id == sel.id).firstOrNull;
      if (hood != null) return _hoodDetail(hood);
    }
    return _riskList(t);
  }

  Widget _riskList(TwinSnapshot t) {
    final risky = t.neighborhoods.where((n) => n.riskScore > 0).toList();
    return PanelCard(
      title: 'Operasyon önceliği',
      subtitle:
          'Açık ihbar, aciliyet, yardım talebi ve buzlu yollardan. Haritada bir mahalleye ya da yola tıklayın.',
      expandChild: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: risky.isEmpty
                ? const EmptyState(
                    icon: Icons.verified_outlined,
                    text:
                        'Mevcut kayıtlarda öncelik puanı üreten olay yok. Bu, tehlike olmadığı anlamına gelmez.')
                : ListView.separated(
                    itemCount: risky.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Pt.border),
                    itemBuilder: (context, i) {
                      final n = risky[i];
                      return InkWell(
                        onTap: () => setState(
                            () => _selected = (kind: 'hood', id: n.id)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 10, horizontal: 2),
                          child: Row(
                            children: [
                              _RiskBadge(
                                  score: n.riskScore, level: n.riskLevel),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(n.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13.5)),
                                    const SizedBox(height: 2),
                                    Text(n.riskReasons.join(' · '),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 12, color: Pt.ink3)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right,
                                  size: 18, color: Pt.ink3),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 10),
          _notes(t),
        ],
      ),
    );
  }

  Widget _roadDetail(TwinRoad r) {
    return PanelCard(
      title: r.name,
      subtitle: _roadClassLabel(r.roadClass),
      expandChild: true,
      trailing: _closeButton(),
      child: ListView(
        children: [
          _DetailBlock(
            title: 'Yol durumu',
            pill: Pill(
                label: _conditionLabel(r.condition),
                color: _conditionInk(r.condition),
                dot: true),
            reasons: r.conditionReasons,
          ),
          const SizedBox(height: 14),
          _DetailBlock(
            title: 'Trafik (tahmini)',
            pill: Pill(
                label: _trafficLabel(r.traffic),
                color: _trafficColor(r.traffic),
                dot: true),
            reasons: r.trafficReasons,
          ),
          const SizedBox(height: 16),
          RoadMarkEditor(
            road: r,
            client: _client,
            enabled: _at == null,
            onChanged: _load,
          ),
        ],
      ),
    );
  }

  Widget _hoodDetail(TwinNeighborhood n) {
    final rows = <(String, String)>[
      ('Nüfus (tahmini)', _thousands(n.population)),
      (
        'Açık ihbar',
        '${n.openReports}${n.urgentReports > 0 ? ' (${n.urgentReports} acil)' : ''}'
      ),
      if (n.openReports > 0)
        ('Ortalama aciliyet', n.avgUrgency.toStringAsFixed(1)),
      ('Yardım bekleyen / güvende', '${n.needHelp} / ${n.safe}'),
      ('Buzlanma ihbarı / yetkili işareti', '${n.icyRoads}'),
      ('Yoğun trafikli yol', '${n.heavyTrafficRoads}'),
      if (n.nearestAssembly != null)
        (
          'En yakın toplanma alanı',
          '${n.nearestAssembly} · ${n.nearestAssemblyKm?.toStringAsFixed(1)} km'
        ),
      if (n.assemblyCapacityRatio != null)
        (
          'Alan / nüfus · paylaşımlı, temsili',
          '%${(n.assemblyCapacityRatio! * 100).round()}'
        ),
    ];
    return PanelCard(
      title: '${n.name} Mahallesi',
      subtitle: 'Sınırlar yaklaşık, nüfus tahmini',
      expandChild: true,
      trailing: _closeButton(),
      child: ListView(
        children: [
          Row(
            children: [
              _RiskBadge(score: n.riskScore, level: n.riskLevel, large: true),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  switch (n.riskLevel) {
                    'HIGH' => 'Yüksek öncelik',
                    'MEDIUM' => 'Orta öncelik',
                    'LOW' => 'Düşük öncelik',
                    _ => 'Bilinmiyor'
                  },
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: _riskColor(n.riskLevel)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (n.riskReasons.isNotEmpty) ...[
            const Text('Neden?',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: Pt.ink2)),
            const SizedBox(height: 4),
            for (final r in n.riskReasons) _Reason(text: r),
            const SizedBox(height: 12),
          ],
          for (final (k, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: Text(k,
                          style:
                              const TextStyle(fontSize: 12.5, color: Pt.ink3))),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(v,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontFeatures: Pt.tabular,
                            fontWeight: FontWeight.w500)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _closeButton() => IconButton(
        tooltip: 'Kapat',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.close, size: 18, color: Pt.ink3),
        onPressed: () => setState(() => _selected = null),
      );

  Widget _notes(TwinSnapshot t) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final n in t.notes)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.info_outline, size: 12, color: Pt.ink3),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                      child: Text(n,
                          style: const TextStyle(
                              fontSize: 11, color: Pt.ink3, height: 1.35))),
                ],
              ),
            ),
        ],
      );
}

// -------------------------------------------------------------------- Yardımcılar

class _Colors {
  static const normal = Color(0xFF9EA3A8);
  static const wet = Color(0xFF3D78B8);
  static const snow = Color(0xFFFFFFFF);
  static const snowCasing = Color(0xFF7D8A96);
  static const iceRisk = Color(0xFF9ADCF5);
  static const ice = Color(0xFF22B5E6);
  static const iceCasing = Color(0xFF0E6E95);
  static const free = Color(0xFF2E9B5D);
  static const moderate = Color(0xFFE2B007);
  static const heavy = Color(0xFFE5730F);
  static const jam = Color(0xFFC0261C);
  static const closed = Color(0xFF7A1010);
}

Color _trafficColor(String t) => switch (t) {
      'CLOSED' => _Colors.closed,
      'JAM' => _Colors.jam,
      'HEAVY' => _Colors.heavy,
      'MODERATE' => _Colors.moderate,
      'FREE' => _Colors.free,
      _ => Pt.ink3,
    };

Color _riskColor(String level) => switch (level) {
      'HIGH' => Pt.danger,
      'MEDIUM' => Pt.warning,
      'LOW' => Pt.success,
      _ => Pt.ink3,
    };

String _conditionLabel(String c) => switch (c) {
      'CLOSED' => 'Kapalı',
      'ICE' => 'Buzlu · yetkili işareti',
      'ICE_REPORTED' => 'Buzlanma bildirildi · doğrulanmadı',
      'ICE_RISK' => 'Buzlanma riski',
      'SNOW' => 'Kar koşulu · kaynağı inceleyin',
      'WET' => 'Islak',
      'NORMAL' => 'Modelde olumsuz koşul yok',
      _ => 'Bilinmiyor',
    };

/// Pill yazısı için okunur renk (beyaz kar okunmaz).
Color _conditionInk(String c) => switch (c) {
      'CLOSED' => _Colors.closed,
      'ICE' => _Colors.iceCasing,
      'ICE_REPORTED' => Pt.warning,
      'ICE_RISK' => _Colors.iceCasing,
      'SNOW' => _Colors.snowCasing,
      'WET' => _Colors.wet,
      _ => Pt.ink3,
    };

String _trafficLabel(String t) => switch (t) {
      'CLOSED' => 'Yol kapalı',
      'JAM' => 'Tıkalı',
      'HEAVY' => 'Yoğun',
      'MODERATE' => 'Orta',
      'FREE' => 'Akıcı · varsayım',
      _ => 'Bilinmiyor',
    };

String _roadClassLabel(String c) => switch (c) {
      'trunk' => 'Ana yol',
      'primary' => 'Birincil yol',
      'secondary' => 'İkincil yol',
      _ => 'Bağlantı yolu',
    };

String _thousands(int n) {
  final s = '$n';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

class _RiskBadge extends StatelessWidget {
  const _RiskBadge(
      {required this.score, required this.level, this.large = false});

  final int score;
  final String level;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = _riskColor(level);
    final s = large ? 46.0 : 36.0;
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text('$score',
          style: TextStyle(
              color: c,
              fontWeight: FontWeight.w700,
              fontSize: large ? 17 : 14,
              fontFeatures: Pt.tabular)),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock(
      {required this.title, required this.pill, required this.reasons});

  final String title;
  final Widget pill;
  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Pt.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pt.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13))),
              pill,
            ],
          ),
          const SizedBox(height: 8),
          if (reasons.isEmpty)
            const _Reason(text: 'Özel bir durum yok')
          else
            for (final r in reasons) _Reason(text: r),
        ],
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6, right: 8),
            child: SizedBox(
                width: 4,
                height: 4,
                child: DecoratedBox(
                    decoration:
                        BoxDecoration(color: Pt.ink3, shape: BoxShape.circle))),
          ),
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 12.5, color: Pt.ink2, height: 1.35))),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: TextStyle(fontSize: 12.5, color: color)),
    );
  }
}
