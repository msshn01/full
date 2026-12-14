import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../../data/city.dart';
import '../../data/transit.dart';
import '../../utils/launch.dart';
import '../../utils/tr_format.dart';
import '../../widgets/motion.dart';

/// Seçilen durak veya otobüs için harita üstünde açılan özet bilgi modeli.
class _SelectedPin {
  const _SelectedPin({
    required this.line,
    required this.title,
    required this.subtitle,
    required this.lat,
    required this.lng,
    this.isBus = false,
  });

  final BusLine line;
  final String title;
  final String subtitle;
  final double lat;
  final double lng;
  final bool isBus;
}

/// Erzincan interaktif toplu taşıma haritası:
/// - OpenStreetMap altlığı (API anahtarsız)
/// - Renkli hat güzergâhları (polylines)
/// - Tıklanabilir durak pimleri ve tek dokunuşla yol tarifi
/// - Sefer saatine göre hat üzerinde ilerleyen tahmini otobüs rozetleri
/// - Yakınlaştır / uzaklaştır / odakla ve tam ekran modu
class ErzincanTransitMap extends StatefulWidget {
  const ErzincanTransitMap({
    super.key,
    required this.lines,
    required this.selectedLineCode,
    required this.onSelectLine,
    this.focusStop,
    this.height = 290,
    this.fullScreen = false,
  });

  final List<BusLine> lines;
  final String? selectedLineCode; // null = tüm hatlar
  final ValueChanged<String?> onSelectLine;
  final BusStop? focusStop;
  final double height;
  final bool fullScreen;

  @override
  State<ErzincanTransitMap> createState() => _ErzincanTransitMapState();
}

class _ErzincanTransitMapState extends State<ErzincanTransitMap> {
  final _mapController = MapController();
  Timer? _busTimer;
  DateTime _now = DateTime.now();
  _SelectedPin? _selectedPin;
  bool _mapReady = false;

  static const _erzincanCenter = LatLng(City.lat, City.lng);

  @override
  void initState() {
    super.initState();
    _busTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void didUpdateWidget(covariant ErzincanTransitMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusStop != null && widget.focusStop != oldWidget.focusStop) {
      final stop = widget.focusStop!;
      final line = widget.lines.where((l) => l.code == widget.selectedLineCode).firstOrNull ?? widget.lines.first;
      _focusOnStop(line, stop);
    } else if (widget.selectedLineCode != oldWidget.selectedLineCode && _mapReady) {
      _fitSelectedOrAll();
    }
  }

  @override
  void dispose() {
    _busTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _fitSelectedOrAll() {
    if (!_mapReady) return;
    final targetLines = widget.selectedLineCode == null
        ? widget.lines
        : widget.lines.where((l) => l.code == widget.selectedLineCode).toList();
    final pts = <LatLng>[
      for (final l in targetLines)
        for (final s in l.stops) LatLng(s.lat, s.lng),
    ];
    if (pts.length < 2) {
      _mapController.move(_erzincanCenter, 13.4);
      return;
    }
    final bounds = LatLngBounds.fromPoints(pts);
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.fromLTRB(44, 58, 44, 68),
      ),
    );
  }

  void _focusOnStop(BusLine line, BusStop stop) {
    HapticFeedback.selectionClick();
    final next = line.nextDepartures(_now, count: 1);
    final nextInfo = next.isEmpty
        ? 'Bugünkü seferler bitti'
        : 'Sonraki sefer: ${TrFormat.time(next.first)} (${next.first.difference(_now).inMinutes} dk)';
    setState(() {
      _selectedPin = _SelectedPin(
        line: line,
        title: stop.name,
        subtitle: [if (stop.landmark != null) stop.landmark!, nextInfo].join(' · '),
        lat: stop.lat,
        lng: stop.lng,
      );
    });
    if (_mapReady) {
      _mapController.move(LatLng(stop.lat, stop.lng), 15.0);
    }
  }

  void _focusOnBus(BusLine line, EstimatedBusPosition pos) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedPin = _SelectedPin(
        line: line,
        title: 'Hat ${line.code} · ${line.name}',
        subtitle: 'Tahmini konum · Sıradaki durak: ${pos.nextStop.name}',
        lat: pos.lat,
        lng: pos.lng,
        isBus: true,
      );
    });
    if (_mapReady) {
      _mapController.move(LatLng(pos.lat, pos.lng), 14.6);
    }
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    HapticFeedback.selectionClick();
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(11.0, 17.5);
    _mapController.move(cam.center, nextZoom);
  }

  void _openFullScreen() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullScreenTransitMapPage(
          lines: widget.lines,
          initialLineCode: widget.selectedLineCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedCode = widget.selectedLineCode;

    // Güzergâh çizgileri: seçili olmayanlar soluklaşır, seçili olan parlak ve üstte çizilir.
    final sortedLines = [...widget.lines]..sort((a, b) {
        final aSel = a.code == selectedCode ? 1 : 0;
        final bSel = b.code == selectedCode ? 1 : 0;
        return aSel.compareTo(bSel);
      });

    final polylines = <Polyline>[];
    for (final line in sortedLines) {
      if (line.stops.length < 2) continue;
      final focused = selectedCode == null || line.code == selectedCode;
      final c = Color(line.colorValue);
      final pts = [for (final s in line.stops) LatLng(s.lat, s.lng)];
      if (focused) {
        // Beyaz dış çerçeve: harita üstünde hat çizgisi çok net seçilsin.
        polylines.add(
          Polyline(
            points: pts,
            strokeWidth: selectedCode == null ? 6.5 : 8.5,
            color: Colors.white.withValues(alpha: 0.9),
          ),
        );
      }
      polylines.add(
        Polyline(
          points: pts,
          strokeWidth: focused ? (selectedCode == null ? 4.0 : 5.5) : 3.0,
          color: focused ? c : c.withValues(alpha: 0.25),
        ),
      );
    }

    // Durak pimleri
    final stopMarkers = <Marker>[];
    for (final line in sortedLines) {
      final focused = selectedCode == null || line.code == selectedCode;
      if (!focused) continue;
      final c = Color(line.colorValue);
      for (final stop in line.stops) {
        final isSelectedStop = _selectedPin != null &&
            !_selectedPin!.isBus &&
            _selectedPin!.title == stop.name &&
            _selectedPin!.line.code == line.code;
        stopMarkers.add(
          Marker(
            point: LatLng(stop.lat, stop.lng),
            width: isSelectedStop ? 34 : 24,
            height: isSelectedStop ? 34 : 24,
            child: GestureDetector(
              onTap: () => _focusOnStop(line, stop),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: isSelectedStop ? c : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelectedStop ? Colors.white : c,
                    width: isSelectedStop ? 3 : 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.24),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: isSelectedStop
                    ? const Icon(Icons.place_rounded, size: 16, color: Colors.white)
                    : Center(
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                        ),
                      ),
              ),
            ),
          ),
        );
      }
    }

    // Canlı (tahmini) otobüs işaretçileri
    final busMarkers = <Marker>[];
    for (final line in sortedLines) {
      final focused = selectedCode == null || line.code == selectedCode;
      if (!focused) continue;
      final pos = line.estimatedPosition(_now);
      if (pos == null) continue;
      final c = Color(line.colorValue);
      busMarkers.add(
        Marker(
          point: LatLng(pos.lat, pos.lng),
          width: 48,
          height: 40,
          child: GestureDetector(
            onTap: () => _focusOnBus(line, pos),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: c.withValues(alpha: 0.45),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.directions_bus_rounded, size: 15, color: Colors.white),
                  const SizedBox(width: 2),
                  Text(
                    line.code,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final mapWidget = ClipRRect(
      borderRadius: widget.fullScreen ? BorderRadius.zero : BorderRadius.circular(20),
      child: Container(
        height: widget.fullScreen ? null : widget.height,
        decoration: BoxDecoration(
          color: const Color(0xFFE7EFF7),
          border: widget.fullScreen ? null : Border.all(color: scheme.outlineVariant),
          borderRadius: widget.fullScreen ? null : BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _erzincanCenter,
                initialZoom: 13.0,
                minZoom: 11.0,
                maxZoom: 17.5,
                onMapReady: () {
                  _mapReady = true;
                  _fitSelectedOrAll();
                },
                onTap: (_, _) {
                  if (_selectedPin != null) setState(() => _selectedPin = null);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.bonanzasoft.sehir_asistan',
                  // Çevrimdışı ortamda veya testlerde hata fırlatmadan temiz zemin bırakır.
                  errorTileCallback: (_, _, _) {},
                ),
                PolylineLayer(polylines: polylines),
                MarkerLayer(markers: stopMarkers),
                MarkerLayer(markers: busMarkers),
              ],
            ),

            // Sol üst: canlı harita rozeti
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.93),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: scheme.outlineVariant),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 8),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PulseDot(color: AppColors.success, size: 6),
                    const SizedBox(width: 4),
                    Text(
                      'Erzincan Hat Haritası',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                    ),
                  ],
                ),
              ),
            ),

            // Sağ üst: harita kontrol butonları
            Positioned(
              top: 10,
              right: 10,
              child: Column(
                children: [
                  if (!widget.fullScreen) ...[
                    _MapControlButton(
                      tooltip: 'Tam ekran harita',
                      icon: Icons.open_in_full_rounded,
                      onTap: _openFullScreen,
                    ),
                    const SizedBox(height: 6),
                  ],
                  _MapControlButton(
                    tooltip: 'Hattı ortala',
                    icon: Icons.my_location_rounded,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _fitSelectedOrAll();
                    },
                  ),
                  const SizedBox(height: 6),
                  _MapControlButton(
                    tooltip: 'Yakınlaştır',
                    icon: Icons.add_rounded,
                    onTap: () => _zoomBy(1.0),
                  ),
                  const SizedBox(height: 4),
                  _MapControlButton(
                    tooltip: 'Uzaklaştır',
                    icon: Icons.remove_rounded,
                    onTap: () => _zoomBy(-1.0),
                  ),
                ],
              ),
            ),

            // Alt bilgi kartı: seçilen durak veya otobüs detayı
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: _selectedPin == null
                    ? Align(
                        key: const ValueKey('hint'),
                        alignment: Alignment.bottomLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Durak veya otobüse dokunun · © OpenStreetMap',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ),
                      )
                    : _SelectedPinBanner(
                        key: ValueKey('${_selectedPin!.line.code}-${_selectedPin!.title}'),
                        pin: _selectedPin!,
                        onClose: () => setState(() => _selectedPin = null),
                      ),
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.fullScreen) return mapWidget;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LineFilterStrip(
          lines: widget.lines,
          selectedCode: selectedCode,
          onSelect: (code) {
            HapticFeedback.selectionClick();
            setState(() => _selectedPin = null);
            widget.onSelectLine(code);
          },
        ),
        const SizedBox(height: 10),
        mapWidget,
      ],
    );
  }
}

class _LineFilterStrip extends StatelessWidget {
  const _LineFilterStrip({
    required this.lines,
    required this.selectedCode,
    required this.onSelect,
  });

  final List<BusLine> lines;
  final String? selectedCode;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      child: Row(
        children: [
          _FilterPill(
            label: 'Tüm Hatlar',
            color: AppColors.brand,
            selected: selectedCode == null,
            onTap: () => onSelect(null),
          ),
          for (final l in lines) ...[
            const SizedBox(width: 8),
            _FilterPill(
              label: 'Hat ${l.code}',
              color: Color(l.colorValue),
              selected: selectedCode == l.code,
              onTap: () => onSelect(selectedCode == l.code ? null : l.code),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : color.withValues(alpha: 0.30),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: selected ? Colors.white : color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: text.labelMedium?.copyWith(
                color: selected ? Colors.white : color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.94),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.14),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 20, color: AppColors.brandDeep),
          ),
        ),
      ),
    );
  }
}

class _SelectedPinBanner extends StatelessWidget {
  const _SelectedPinBanner({
    super.key,
    required this.pin,
    required this.onClose,
  });

  final _SelectedPin pin;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final c = Color(pin.line.colorValue);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              pin.isBus ? Icons.directions_bus_rounded : Icons.place_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  pin.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                Text(
                  pin.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (!pin.isBus)
            IconButton(
              tooltip: 'Yol tarifi',
              style: IconButton.styleFrom(
                backgroundColor: c.withValues(alpha: 0.12),
              ),
              onPressed: () => openMap(context, pin.lat, pin.lng, pin.title),
              icon: Icon(Icons.directions_rounded, color: c, size: 20),
            ),
          IconButton(
            tooltip: 'Kapat',
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Tam ekran Erzincan Ulaşım Haritası sayfası.
class FullScreenTransitMapPage extends StatefulWidget {
  const FullScreenTransitMapPage({
    super.key,
    required this.lines,
    this.initialLineCode,
  });

  final List<BusLine> lines;
  final String? initialLineCode;

  @override
  State<FullScreenTransitMapPage> createState() => _FullScreenTransitMapPageState();
}

class _FullScreenTransitMapPageState extends State<FullScreenTransitMapPage> {
  late String? _selectedCode = widget.initialLineCode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Erzincan Ulaşım Haritası'),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.brandDeep, AppColors.brand],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.cardSurface,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
            child: _LineFilterStrip(
              lines: widget.lines,
              selectedCode: _selectedCode,
              onSelect: (code) => setState(() => _selectedCode = code),
            ),
          ),
          Expanded(
            child: ErzincanTransitMap(
              lines: widget.lines,
              selectedLineCode: _selectedCode,
              onSelectLine: (code) => setState(() => _selectedCode = code),
              fullScreen: true,
            ),
          ),
        ],
      ),
    );
  }
}
