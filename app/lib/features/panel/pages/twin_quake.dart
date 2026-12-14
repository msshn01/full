import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/api_client.dart';
import '../data/twin_models.dart';
import '../ui/city_map.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Dijital ikizde deprem senaryosu: hazır senaryo ya da büyüklük / derinlik / saat / merkez üssü seçilir,
/// sunucu (`POST /api/panel/twin/simulate`) mahalle bazında doğrulanmamış demo göstergeleri döner.
/// Hiçbir şey kaydedilmez, vatandaşlara bildirim gitmez.
class QuakeView extends StatefulWidget {
  const QuakeView({super.key, required this.twin, required this.client});

  /// Yol çizgileri ve mahalle sınırları buradan alınır.
  final TwinSnapshot twin;
  final ApiClient client;

  @override
  State<QuakeView> createState() => _QuakeViewState();
}

class _QuakeViewState extends State<QuakeView> {
  String? _preset = QuakePreset.all.first.id;
  double _magnitude = QuakePreset.all.first.magnitude;
  double _depth = QuakePreset.all.first.depthKm;
  int _hour = QuakePreset.all.first.localHour;
  LatLng _epicenter = QuakePreset.all.first.epicenter;

  QuakeResult? _result;
  bool _running = false;
  String? _error;
  bool _picking = false;
  String? _selectedHood;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _error = null;
    });
    final body = <String, dynamic>{
      if (_preset != null) 'preset': _preset,
      'lat': _epicenter.latitude,
      'lng': _epicenter.longitude,
      'magnitude': _magnitude,
      'depthKm': _depth,
      'localHour': _hour,
    };
    try {
      final json = await widget.client.post('/api/panel/twin/simulate', body)
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _result = QuakeResult.fromJson(json);
        _running = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = e is ApiException
            ? 'Senaryo çalıştırılamadı: ${e.message}'
            : 'Sunucuya ulaşılamadı.';
      });
    }
  }

  void _applyPreset(QuakePreset p) {
    setState(() {
      _preset = p.id;
      _magnitude = p.magnitude;
      _depth = p.depthKm;
      _hour = p.localHour;
      _epicenter = p.epicenter;
      _selectedHood = null;
    });
    _run();
  }

  /// Elle bir değer değişince senaryo "özel" olur.
  void _custom(VoidCallback change, {bool run = true}) {
    setState(() {
      change();
      _preset = null;
    });
    if (run) _run();
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 980;
      final side =
          SizedBox(width: wide ? 360 : double.infinity, child: _side(r));
      final map = _map(r);
      final bodyHeight = wide ? math.max(c.maxHeight - 40, 560.0) : 1100.0;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Banner(),
            const SizedBox(height: 12),
            _kpis(r),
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
                        Expanded(flex: 3, child: side)
                      ],
                    ),
            ),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------- KPI

  Widget _kpis(QuakeResult? r) {
    final t = r?.totals ?? const QuakeTotals();
    final s = r?.scenario;
    final tiles = [
      KpiTile(
        label: 'Temsili şiddet göstergesi',
        value: s == null ? '—' : s.cityCenterRoman,
        hint: s == null
            ? 'Hesaplanıyor'
            : 'Demo ölçeği ${s.cityCenterMmi.toStringAsFixed(1)} · doğrulanmamış',
        tone: s == null ? null : quakeColor(s.cityCenterMmi),
        icon: Icons.vibration,
      ),
      KpiTile(
        label: 'Enkaz etkisi · demo',
        value: r == null ? '—' : '≈${approx(t.trapped)}',
        hint: 'Varsayımsal kişi sayısı; saha tahmini değil',
        tone: t.trapped > 0 ? Pt.danger : null,
        icon: Icons.construction_outlined,
      ),
      KpiTile(
        label: 'Yaralı sayısı · demo',
        value: r == null ? '—' : '≈${approx(t.injured)}',
        hint: 'Doğrulanmamış senaryo varsayımı',
        tone: t.injured > 0 ? Pt.warning : null,
        icon: Icons.healing_outlined,
      ),
      KpiTile(
        label: 'Barınma ihtiyacı · demo',
        value: r == null ? '—' : '≈${approx(t.needShelter)}',
        hint: 'Barınma kapasitesi / açığı bilinmiyor',
        tone: null,
        icon: Icons.night_shelter_outlined,
      ),
      KpiTile(
        label: 'İnceleme adayı yol · demo',
        value: r == null ? '—' : '${t.roadsHighRisk}',
        hint: '${widget.twin.roads.length} ana yol parçasından',
        tone: t.roadsHighRisk > 0 ? Pt.danger : null,
        icon: Icons.alt_route,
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

  Widget _map(QuakeResult? r) {
    final hoodImpact = {
      for (final h in r?.neighborhoods ?? const <QuakeHood>[]) h.id: h
    };
    final areas = [
      for (final n in widget.twin.neighborhoods)
        if (hoodImpact[n.id] case final h?)
          MapArea(
            id: n.id,
            polygons: n.polygons,
            fill: quakeColor(h.mmi).withValues(alpha: 0.38),
            border: quakeColor(h.mmi).withValues(alpha: 0.8),
            selected: _selectedHood == n.id,
          ),
    ];
    final lines = <MapLine>[
      for (final road in widget.twin.roads)
        if (road.points.length >= 2)
          switch (r?.roads[road.id]?.risk) {
            'HIGH' => MapLine(
                id: road.id,
                points: road.points,
                color: const Color(0xFF7A1010),
                width: 2.5,
                dashed: true),
            'MEDIUM' => MapLine(
                id: road.id,
                points: road.points,
                color: const Color(0xFFE5730F),
                width: 3),
            _ => MapLine(
                id: road.id,
                points: road.points,
                color: const Color(0xFF8C9196),
                width: 2.5),
          },
    ];
    final pins = <MapPin>[
      for (final a in r?.assemblyPoints ?? const <QuakeAssembly>[])
        MapPin(
          lat: a.point.latitude,
          lng: a.point.longitude,
          color: a.loadRatio == null
              ? Pt.ink3
              : a.loadRatio! > 1
                  ? Pt.danger
                  : Pt.success,
          square: true,
          size: 13,
          tooltip:
              '${a.name}\n${a.demand} temsili yük · toplanma kapasitesi ${a.capacity ?? '?'}',
        ),
      MapPin(
        lat: _epicenter.latitude,
        lng: _epicenter.longitude,
        color: Pt.ink,
        size: 20,
        tooltip:
            'Merkez üssü · M${_magnitude.toStringAsFixed(1)}, ${_depth.round()} km',
      ),
    ];
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (v, l) in const [
              (5.5, '≤V'),
              (6.5, 'VI'),
              (7.5, 'VII'),
              (8.5, 'VIII'),
              (9.5, 'IX+')
            ])
              LegendItem(color: quakeColor(v), label: l, square: true),
          ],
        ),
        const SizedBox(height: 5),
        const Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            LegendItem(color: Pt.ink, label: 'Merkez üssü'),
            LegendItem(
                color: Color(0xFF7A1010),
                label: 'İnceleme adayı · demo',
                line: true),
            LegendItem(color: Color(0xFFE5730F), label: 'Kısmi', line: true),
            LegendItem(
                color: Pt.danger, label: 'Kapasite aşımı · demo', square: true),
          ],
        ),
      ],
    );

    return PanelCard(
      title: 'Deprem senaryosu',
      subtitle: r?.scenario.label ?? 'Hesaplanıyor…',
      expandChild: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_running)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          _picking
              ? FilledButton.icon(
                  onPressed: () => setState(() => _picking = false),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Seçimi iptal et'),
                )
              : OutlinedButton.icon(
                  onPressed: () => setState(() => _picking = true),
                  icon: const Icon(Icons.my_location, size: 16),
                  label: const Text('Merkez üssünü haritadan seç'),
                ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CityMap(
              pins: pins,
              lines: lines,
              areas: areas,
              zoom: 12.2,
              legend: legend,
              onAreaTap: (id) => setState(() => _selectedHood = id),
              onEmptyTap: () => setState(() => _selectedHood = null),
              onPointTap: _picking
                  ? (p) {
                      _picking = false;
                      _custom(() => _epicenter = p);
                    }
                  : null,
            ),
          ),
          if (_picking)
            Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: Center(
                child: GlassBox(
                  dark: true,
                  radius: Pt.radiusPill,
                  blur: 18,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.my_location_rounded,
                          color: Colors.white, size: 15),
                      SizedBox(width: 8),
                      Text(
                          'Depremin merkez üssü için haritada bir noktaya tıklayın',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Yan panel

  Widget _side(QuakeResult? r) {
    final hood = _selectedHood == null
        ? null
        : r?.neighborhoods.where((h) => h.id == _selectedHood).firstOrNull;
    return Surface(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: ListView(
        children: [
          _controls(),
          const Divider(height: 28, color: Pt.border),
          if (_error != null) ...[
            Text(_error!,
                style: const TextStyle(color: Pt.danger, fontSize: 12.5)),
            const SizedBox(height: 10),
          ],
          if (hood != null)
            _hoodDetail(hood)
          else if (r != null)
            _priorities(r),
          if (r != null) ...[
            const SizedBox(height: 14),
            for (final n in r.notes)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('• $n',
                    style: const TextStyle(
                        fontSize: 11, color: Pt.ink3, height: 1.35)),
              ),
          ],
        ],
      ),
    );
  }

  Widget _controls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Senaryo',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in QuakePreset.all)
              ChoiceChip(
                label: Text(p.label, style: const TextStyle(fontSize: 12)),
                selected: _preset == p.id,
                onSelected: (_) => _applyPreset(p),
                visualDensity: VisualDensity.compact,
              ),
            if (_preset == null)
              const ChoiceChip(
                label: Text('Özel', style: TextStyle(fontSize: 12)),
                selected: true,
                onSelected: null,
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 12),
        _slider(
            'Büyüklük',
            'M${_magnitude.toStringAsFixed(1)}',
            _magnitude,
            4.5,
            7.8,
            33,
            (v) => setState(() => _magnitude = v),
            (v) => _custom(() => _magnitude = v)),
        _slider(
            'Derinlik',
            '${_depth.round()} km',
            _depth,
            2,
            40,
            38,
            (v) => setState(() => _depth = v),
            (v) => _custom(() => _depth = v)),
        _slider(
            'Saat',
            '${_hour.toString().padLeft(2, '0')}:00',
            _hour.toDouble(),
            0,
            23,
            23,
            (v) => setState(() => _hour = v.round()),
            (v) => _custom(() => _hour = v.round())),
        Text(
          'Merkez üssü: ${_epicenter.latitude.toStringAsFixed(3)}, ${_epicenter.longitude.toStringAsFixed(3)}',
          style: const TextStyle(
              fontSize: 11.5, color: Pt.ink3, fontFeatures: Pt.tabular),
        ),
      ],
    );
  }

  Widget _slider(
      String label,
      String value,
      double v,
      double min,
      double max,
      int divisions,
      ValueChanged<double> onChanged,
      ValueChanged<double> onChangeEnd) {
    return Row(
      children: [
        SizedBox(
            width: 66,
            child: Text(label,
                style: const TextStyle(fontSize: 12.5, color: Pt.ink2))),
        Expanded(
          child: Slider(
            value: v.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: Pt.tabular)),
        ),
      ],
    );
  }

  Widget _priorities(QuakeResult r) {
    final top = r.neighborhoods
        .where((h) => h.trapped > 0 || h.mmi >= 7)
        .take(6)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Öncelikler',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 6),
        for (final (i, p) in r.priorities.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: Pt.dangerSoft,
                      borderRadius: BorderRadius.circular(5)),
                  child: Text('${i + 1}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Pt.danger)),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(p,
                        style: const TextStyle(fontSize: 12.5, height: 1.4))),
              ],
            ),
          ),
        if (top.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text('Temsili inceleme sırası',
              style: TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 13, color: Pt.ink2)),
          const SizedBox(height: 4),
          for (final h in top)
            InkWell(
              onTap: () => setState(() => _selectedHood = h.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    _MmiBadge(h.mmi, h.mmiRoman),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(h.name,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w500))),
                    Text('≈${approx(h.trapped)} kişi · demo',
                        style: const TextStyle(
                            fontSize: 12,
                            color: Pt.ink3,
                            fontFeatures: Pt.tabular)),
                    const Icon(Icons.chevron_right, size: 16, color: Pt.ink3),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _hoodDetail(QuakeHood h) {
    final rows = <(String, String)>[
      ('Merkez üssüne uzaklık', '${h.distanceKm.toStringAsFixed(1)} km'),
      ('Nüfus (tahmini)', '${h.population}'),
      (
        'Ağır hasar payı · varsayım',
        '%${(h.heavyDamageShare * 100).toStringAsFixed(1)}'
      ),
      (
        'Orta hasar payı · varsayım',
        '%${(h.moderateDamageShare * 100).toStringAsFixed(1)}'
      ),
      ('Enkaz etkisi · demo', '≈${approx(h.trapped)} kişi · demo'),
      ('Yaralı · demo', '≈${approx(h.injured)} kişi'),
      ('Barınma ihtiyacı · demo', '≈${approx(h.needShelter)} kişi'),
      if (h.assignedAssembly != null)
        ('Kuş uçuşu en yakın alan', h.assignedAssembly!),
      ('Temsili inceleme sırası', '${h.rank}.'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _MmiBadge(h.mmi, h.mmiRoman, large: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${h.name} Mahallesi',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15)),
                  Text(
                      'Temsili gösterge ${h.mmiRoman} (${h.mmi.toStringAsFixed(1)})',
                      style: const TextStyle(fontSize: 12, color: Pt.ink3)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Kapat',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18, color: Pt.ink3),
              onPressed: () => setState(() => _selectedHood = null),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final (k, v) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: Text(k,
                        style:
                            const TextStyle(fontSize: 12.5, color: Pt.ink3))),
                Flexible(
                  child: Text(v,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          fontFeatures: Pt.tabular)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Şiddete göre renk (sarıdan koyu kırmızıya).
Color quakeColor(double mmi) {
  if (mmi < 6) return const Color(0xFFE9D98A);
  if (mmi < 7) return const Color(0xFFF2B04B);
  if (mmi < 8) return const Color(0xFFE4733A);
  if (mmi < 9) return const Color(0xFFC63A2B);
  return const Color(0xFF7E1616);
}

/// Sahte kesinlik olmasın: 50'den büyük sayılar 10'a yuvarlanır (sunucudaki `approx` ile aynı).
String approx(int n) => n > 50 ? '${(n / 10).round() * 10}' : '$n';

class _MmiBadge extends StatelessWidget {
  const _MmiBadge(this.mmi, this.roman, {this.large = false});

  final double mmi;
  final String roman;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final s = large ? 44.0 : 30.0;
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: quakeColor(mmi),
        borderRadius: BorderRadius.circular(11),
        boxShadow: [
          BoxShadow(
              color: quakeColor(mmi).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Text(roman,
          style: TextStyle(
              color: mmi >= 7 ? Colors.white : Pt.ink,
              fontWeight: FontWeight.w700,
              fontSize: large ? 15 : 12)),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: Pt.warningSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pt.warning.withValues(alpha: 0.28)),
      ),
      child: const Row(
        children: [
          Icon(Icons.science_outlined, size: 17, color: Pt.warning),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'TEMSİLİ MODEL · Bilimsel doğrulama ve bina envanteri yok. Sayılar demo varsayımlarıdır; '
              'bina dayanıklılığı, gerçek hasar veya yol güvenliği sonucu vermez.',
              style: TextStyle(fontSize: 12.5, color: Pt.ink2),
            ),
          ),
        ],
      ),
    );
  }
}
