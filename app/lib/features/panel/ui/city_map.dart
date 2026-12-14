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

/// OpenStreetMap üzerinde Erzincan haritası (API anahtarı gerekmez).
class CityMap extends StatefulWidget {
  const CityMap({super.key, required this.pins, this.focus, this.zoom = 14, this.legend});

  final List<MapPin> pins;
  final LatLng? focus;
  final double zoom;
  final Widget? legend;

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
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.bonanzasoft.sehir',
                tileBuilder: _muted,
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
  const LegendItem({super.key, required this.color, required this.label, this.square = false});

  final Color color;
  final String label;
  final bool square;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: square ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: square ? BorderRadius.circular(2) : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: Pt.ink2)),
        ],
      ),
    );
  }
}
