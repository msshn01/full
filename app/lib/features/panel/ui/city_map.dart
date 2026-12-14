import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'tokens.dart';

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

/// OpenStreetMap üzerinde Erzincan haritası (API anahtarı gerekmez).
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

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(Pt.radius - 2),
      child: Stack(
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: widget.focus ?? CityMap.erzincan,
              initialZoom: widget.zoom,
              minZoom: 11,
              maxZoom: 18,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onTap: (_, p) => _handleTap(p),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.bonanzasoft.sehir',
                tileBuilder: _muted,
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
                          borderColor: a.selected ? Pt.ink : a.border,
                          borderStrokeWidth: a.selected ? 2.5 : 1,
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
                        borderColor: l.selected ? Pt.ink : (l.casing ?? Colors.transparent),
                        borderStrokeWidth: l.selected ? 2 : (l.casing == null ? 0 : 1.2),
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
                      width: p.size + 12,
                      height: p.size + 12,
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
          if (widget.legend != null)
            Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: Pt.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Pt.border),
                ),
                child: widget.legend,
              ),
            ),
        ],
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

  /// Harita karolarını hafif soldurur; renkli noktalar öne çıksın.
  static Widget _muted(BuildContext context, Widget tile, TileImage image) => ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.75, 0.15, 0.05, 0, 12, //
          0.12, 0.78, 0.05, 0, 12, //
          0.12, 0.15, 0.68, 0, 12, //
          0, 0, 0, 1, 0,
        ]),
        child: tile,
      );
}

class _PinDot extends StatelessWidget {
  const _PinDot({required this.pin});

  final MapPin pin;

  @override
  Widget build(BuildContext context) {
    final s = pin.selected ? pin.size + 6 : pin.size;
    final dot = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: s,
      height: s,
      decoration: BoxDecoration(
        color: pin.color,
        shape: pin.square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: pin.square ? BorderRadius.circular(3) : null,
        border: Border.all(color: Colors.white, width: pin.selected ? 3 : 2),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: pin.selected ? 8 : 3,
              offset: const Offset(0, 1)),
        ],
      ),
    );
    Widget child = Center(child: dot);
    if (pin.onTap != null) {
      child = MouseRegion(
        cursor: SystemMouseCursors.click,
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
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: line ? 16 : 9,
            height: line ? 4 : 9,
            decoration: BoxDecoration(
              color: color,
              shape: square || line ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: square || line ? BorderRadius.circular(2) : null,
              border: line ? Border.all(color: Pt.ink3.withValues(alpha: 0.5), width: 0.5) : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: Pt.ink2)),
        ],
      ),
    );
  }
}
