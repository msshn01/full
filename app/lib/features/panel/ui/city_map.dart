import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'tokens.dart';
import 'widgets.dart';

/// Harita görünüm stili — hepsi OpenStreetMap karoları üzerinde anında renk filtresiyle çalışır
/// (ek sunucu/CORS bağımlılığı olmadan %100 güvenilir).
enum _MapStyle {
  clean('Açık'),
  dark('Koyu'),
  standard('Detaylı');

  const _MapStyle(this.label);

  final String label;
}

/// Haritadaki tek nokta.
class MapPin {
  const MapPin({
    required this.lat,
    required this.lng,
    required this.color,
    this.size = 14,
    this.square = false,
    this.selected = false,
    this.tooltip,
    this.onTap,
  });

  final double lat;
  final double lng;
  final Color color;
  final double size;
  final bool square;
  final bool selected;
  final String? tooltip;
  final VoidCallback? onTap;
}

/// Haritadaki çizgi (ör. yol). Noktalar [lat, lng].
class MapLine {
  const MapLine({
    required this.id,
    required this.points,
    required this.color,
    this.width = 4,
    this.casing,
    this.dashed = false,
    this.selected = false,
  });

  final String id;
  final List<LatLng> points;
  final Color color;
  final double width;

  /// Çizginin kenar rengi (ör. beyaz yol üstünde okunsun diye koyu kenar).
  final Color? casing;
  final bool dashed;
  final bool selected;
}

/// Haritadaki alan (ör. mahalle). [rings]: ilk halka dış sınır, diğerleri delik.
class MapArea {
  const MapArea({
    required this.id,
    required this.polygons,
    required this.fill,
    required this.border,
    this.selected = false,
  });

  final String id;
  final List<List<List<LatLng>>> polygons;
  final Color fill;
  final Color border;
  final bool selected;

  bool contains(LatLng p) {
    for (final rings in polygons) {
      var inside = false;
      for (final ring in rings) {
        if (_inRing(ring, p)) inside = !inside;
      }
      if (inside) return true;
    }
    return false;
  }

  static bool _inRing(List<LatLng> ring, LatLng p) {
    var c = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
          p.longitude <
              (b.longitude - a.longitude) * (p.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude) {
        c = !c;
      }
    }
    return c;
  }
}

/// Apple Maps / Liquid Glass tarzı Erzincan haritası (API anahtarı gerekmez).
class CityMap extends StatefulWidget {
  const CityMap({
    super.key,
    required this.pins,
    this.lines = const [],
    this.areas = const [],
    this.focus,
    this.zoom = 14,
    this.legend,
    this.onLineTap,
    this.onAreaTap,
    this.onEmptyTap,
    this.onPointTap,
  });

  final List<MapPin> pins;
  final List<MapLine> lines;
  final List<MapArea> areas;
  final LatLng? focus;
  final double zoom;
  final Widget? legend;

  /// Haritaya tıklanınca: önce yakındaki çizgi, yoksa alan, yoksa boş tıklama.
  final ValueChanged<String>? onLineTap;
  final ValueChanged<String>? onAreaTap;
  final VoidCallback? onEmptyTap;

  /// Verilirse her tıklama yalnızca buna gider (ör. haritadan nokta seçme modu).
  final ValueChanged<LatLng>? onPointTap;

  static const erzincan = LatLng(39.7500, 39.4920);

  @override
  State<CityMap> createState() => _CityMapState();
}

class _CityMapState extends State<CityMap> {
  final _controller = MapController();
  _MapStyle _style = _MapStyle.clean;

  @override
  void didUpdateWidget(covariant CityMap old) {
    super.didUpdateWidget(old);
    final f = widget.focus;
    if (f != null && f != old.focus) {
      try {
        _controller.move(f, _controller.camera.zoom < 15 ? 15 : _controller.camera.zoom);
      } catch (_) {
        // Harita henüz çizilmediyse odaklama sonraki karede olur.
      }
    }
  }

  void _zoomBy(double delta) {
    try {
      final cam = _controller.camera;
      _controller.move(cam.center, (cam.zoom + delta).clamp(11.0, 18.0));
    } catch (_) {}
  }

  void _recenter() {
    try {
      _controller.move(widget.focus ?? CityMap.erzincan, widget.zoom);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _style == _MapStyle.dark;
    final selectedOutline = isDark ? Colors.white : Pt.ink;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pt.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: widget.focus ?? CityMap.erzincan,
                initialZoom: widget.zoom,
                minZoom: 11,
                maxZoom: 18,
                backgroundColor: isDark ? const Color(0xFF151922) : const Color(0xFFEDF1F5),
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onTap: (_, p) => _handleTap(p),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.bonanzasoft.sehir',
                  tileBuilder: _tileFilter(_style),
                ),
                if (widget.areas.isNotEmpty)
                  PolygonLayer(
                    polygons: [
                      for (final a in widget.areas)
                        for (final rings in a.polygons)
                          Polygon(
                            points: rings.first,
                            holePointsList: rings.length > 1 ? rings.sublist(1) : null,
                            color: a.fill,
                            borderColor: a.selected ? selectedOutline : a.border,
                            borderStrokeWidth: a.selected ? 2.5 : 1.1,
                          ),
                    ],
                  ),
                if (widget.lines.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      for (final l in widget.lines)
                        Polyline(
                          points: l.points,
                          color: l.color,
                          strokeWidth: l.selected ? l.width + 3 : l.width,
                          borderColor: l.selected ? selectedOutline : (l.casing ?? Colors.transparent),
                          borderStrokeWidth: l.selected ? 2.2 : (l.casing == null ? 0 : 1.2),
                          pattern: l.dashed
                              ? StrokePattern.dashed(segments: const [8, 6])
                              : const StrokePattern.solid(),
                        ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    for (final p in widget.pins)
                      Marker(
                        point: LatLng(p.lat, p.lng),
                        width: p.size + 22,
                        height: p.size + 22,
                        child: _PinDot(pin: p),
                      ),
                  ],
                ),
                const RichAttributionWidget(
                  alignment: AttributionAlignment.bottomRight,
                  attributions: [TextSourceAttribution('OpenStreetMap katkıcıları')],
                ),
              ],
            ),

            // Sağ üst: yüzen Liquid Glass harita stili seçici + yakınlaştırma & odaklama kontrolleri.
            Positioned(
              top: 12,
              right: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _StyleSwitcher(
                    current: _style,
                    dark: isDark,
                    onChanged: (s) => setState(() => _style = s),
                  ),
                  const SizedBox(height: 10),
                  GlassBox(
                    radius: 14,
                    blur: 18,
                    dark: isDark,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MapIconButton(
                          icon: Icons.add_rounded,
                          tooltip: 'Yakınlaştır',
                          dark: isDark,
                          onTap: () => _zoomBy(1),
                        ),
                        Container(
                          width: 24,
                          height: 1,
                          color: isDark ? Colors.white.withValues(alpha: 0.14) : Pt.border,
                        ),
                        _MapIconButton(
                          icon: Icons.remove_rounded,
                          tooltip: 'Uzaklaştır',
                          dark: isDark,
                          onTap: () => _zoomBy(-1),
                        ),
                        Container(
                          width: 24,
                          height: 1,
                          color: isDark ? Colors.white.withValues(alpha: 0.14) : Pt.border,
                        ),
                        _MapIconButton(
                          icon: Icons.my_location_rounded,
                          tooltip: 'Erzincan merkezine odaklan',
                          dark: isDark,
                          onTap: _recenter,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Sol alt: yüzen Liquid Glass harita açıklaması (lejant).
            if (widget.legend != null)
              Positioned(
                left: 12,
                bottom: 12,
                child: GlassBox(
                  radius: 14,
                  blur: 18,
                  dark: isDark,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: isDark ? Colors.white.withValues(alpha: 0.88) : Pt.ink2),
                    child: widget.legend!,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _handleTap(LatLng p) {
    if (widget.onPointTap != null) {
      widget.onPointTap!(p);
      return;
    }
    if (widget.onLineTap != null && widget.lines.isNotEmpty) {
      double zoom;
      try {
        zoom = _controller.camera.zoom;
      } catch (_) {
        zoom = widget.zoom;
      }
      // ekranda ~10 piksel: zoom 15'te ~45 m
      final limit = 45 * math.pow(2, 15 - zoom);
      String? best;
      var bestD = double.infinity;
      for (final l in widget.lines) {
        final d = _distanceToLine(p, l.points);
        if (d < bestD) {
          bestD = d;
          best = l.id;
        }
      }
      if (best != null && bestD <= limit) {
        widget.onLineTap!(best);
        return;
      }
    }
    if (widget.onAreaTap != null) {
      for (final a in widget.areas) {
        if (a.contains(p)) {
          widget.onAreaTap!(a.id);
          return;
        }
      }
    }
    widget.onEmptyTap?.call();
  }

  /// Metre cinsinden noktanın çizgiye uzaklığı (şehir ölçeğinde düz izdüşüm).
  static double _distanceToLine(LatLng p, List<LatLng> line) {
    const mLat = 111320.0;
    final mLng = mLat * math.cos(p.latitude * math.pi / 180);
    var best = double.infinity;
    for (var i = 1; i < line.length; i++) {
      final ax = (line[i - 1].longitude - p.longitude) * mLng, ay = (line[i - 1].latitude - p.latitude) * mLat;
      final bx = (line[i].longitude - p.longitude) * mLng, by = (line[i].latitude - p.latitude) * mLat;
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
      final x = ax + t * dx, y = ay + t * dy;
      best = math.min(best, math.sqrt(x * x + y * y));
    }
    return best;
  }

  /// Seçilen Apple Maps görünümüne göre karo renk filtresi.
  static TileBuilder _tileFilter(_MapStyle style) => switch (style) {
        // Apple Maps açık görünüm: ferah, yumuşak kontrastlı, pin ve yolları öne çıkaran ton.
        _MapStyle.clean => (context, tile, image) => ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                0.78, 0.14, 0.06, 0, 14, //
                0.10, 0.80, 0.08, 0, 14, //
                0.10, 0.14, 0.78, 0, 18, //
                0, 0, 0, 1, 0,
              ]),
              child: tile,
            ),
        // Apple Maps koyu mod: koyu lacivert-antrasit zemin üzerinde okunaklı açık yollar.
        _MapStyle.dark => (context, tile, image) => ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                -0.82, 0.0, 0.0, 0, 235, //
                0.0, -0.82, 0.0, 0, 240, //
                0.0, 0.0, -0.78, 0, 250, //
                0, 0, 0, 1, 0,
              ]),
              child: tile,
            ),
        // Standart OpenStreetMap detayları.
        _MapStyle.standard => (context, tile, image) => tile,
      };
}

class _StyleSwitcher extends StatelessWidget {
  const _StyleSwitcher({required this.current, required this.dark, required this.onChanged});

  final _MapStyle current;
  final bool dark;
  final ValueChanged<_MapStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassBox(
      radius: Pt.radiusPill,
      blur: 18,
      dark: dark,
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in _MapStyle.values)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onChanged(s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: s == current
                        ? (dark ? Colors.white.withValues(alpha: 0.22) : Pt.accent)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(Pt.radiusPill),
                  ),
                  child: Text(
                    s.label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: s == current
                          ? Colors.white
                          : (dark ? Colors.white.withValues(alpha: 0.72) : Pt.ink2),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapIconButton extends StatefulWidget {
  const _MapIconButton({required this.icon, required this.tooltip, required this.dark, required this.onTap});

  final IconData icon;
  final String tooltip;
  final bool dark;
  final VoidCallback onTap;

  @override
  State<_MapIconButton> createState() => _MapIconButtonState();
}

class _MapIconButtonState extends State<_MapIconButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.dark ? Colors.white : Pt.ink;
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 36,
            height: 36,
            color: _hover ? fg.withValues(alpha: 0.08) : Colors.transparent,
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 18, color: fg.withValues(alpha: _hover ? 1 : 0.82)),
          ),
        ),
      ),
    );
  }
}

class _PinDot extends StatefulWidget {
  const _PinDot({required this.pin});

  final MapPin pin;

  @override
  State<_PinDot> createState() => _PinDotState();
}

class _PinDotState extends State<_PinDot> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final pin = widget.pin;
    final active = pin.selected || _hover;
    final s = pin.selected ? pin.size + 6 : (_hover ? pin.size + 3 : pin.size);

    final dot = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: s,
      height: s,
      decoration: BoxDecoration(
        color: pin.color,
        shape: pin.square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: pin.square ? BorderRadius.circular(4) : null,
        border: Border.all(color: Colors.white, width: pin.selected ? 3 : 2.2),
        boxShadow: [
          if (active)
            BoxShadow(
              color: pin.color.withValues(alpha: 0.42),
              blurRadius: 12,
              spreadRadius: 2,
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: active ? 8 : 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
    );

    Widget child = Center(child: dot);
    if (pin.onTap != null) {
      child = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(onTap: pin.onTap, child: child),
      );
    }
    if (pin.tooltip != null) child = Tooltip(message: pin.tooltip!, child: child);
    return child;
  }
}

/// Harita açıklaması satırı.
class LegendItem extends StatelessWidget {
  const LegendItem({super.key, required this.color, required this.label, this.square = false, this.line = false});

  final Color color;
  final String label;
  final bool square;

  /// Çizgi örneği (yol rengi).
  final bool line;

  @override
  Widget build(BuildContext context) {
    final textColor = DefaultTextStyle.of(context).style.color ?? Pt.ink2;
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: line ? 16 : 9,
            height: line ? 4.5 : 9,
            decoration: BoxDecoration(
              color: color,
              shape: square || line ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: square || line ? BorderRadius.circular(3) : null,
              border: line ? Border.all(color: textColor.withValues(alpha: 0.3), width: 0.5) : null,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 4),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textColor)),
        ],
      ),
    );
  }
}
