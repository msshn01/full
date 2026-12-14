import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme.dart';
import '../../../core/services.dart';
import '../../../data/city.dart';
import '../../../utils/launch.dart';
import '../../../widgets/ui.dart';
import '../mesh_widgets.dart';
import 'assembly_points.dart';

/// En yakın acil toplanma alanları: harita + mesafe + yol tarifi.
/// İnternet yoksa telefonda saklanan / uygulamaya gömülü liste kullanılır.
class AssemblyPointsPage extends StatefulWidget {
  const AssemblyPointsPage({super.key, this.loader});

  /// Testler için; verilmezse sunucu + telefon konumu kullanılır.
  final Future<AssemblyPointsResult> Function()? loader;

  @override
  State<AssemblyPointsPage> createState() => _AssemblyPointsPageState();
}

class _AssemblyPointsPageState extends State<AssemblyPointsPage> {
  Future<AssemblyPointsResult>? _future;
  final _map = MapController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<AssemblyPointsResult> _load() {
    final loader = widget.loader;
    if (loader != null) return loader();
    final services = ServicesScope.of(context);
    return loadAssemblyPoints(api: services.api, location: services.location);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Toplanma alanları'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<AssemblyPointsResult>(
        future: _future,
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) {
            return const LoadingBlock(
              label: 'Konumun ve toplanma alanları alınıyor…',
            );
          }
          return _content(context, data);
        },
      ),
    );
  }

  Widget _content(BuildContext context, AssemblyPointsResult data) {
    final text = Theme.of(context).textTheme;
    final nearest = data.nearest;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (data.me == null) ...[
          AlertBox(
            level: StatusLevel.warning,
            title: 'Konumun alınamadı',
            message: 'Alanlar mesafeye göre sıralanamadı. Konum iznini ve GPS\'i açıp yenile.',
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  ServicesScope.of(context).location.openSettings(),
              icon: const Icon(Icons.settings_rounded),
              label: const Text('Konum ayarlarını aç'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (nearest != null) ...[
          _NearestCard(point: nearest, located: data.me != null),
          const SizedBox(height: AppSpacing.md),
        ],
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: SizedBox(height: 260, child: _mapView(data)),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Tüm alanlar',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final p in data.points)
          _PointTile(point: p, onShow: () => _focus(p)),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${switch (data.source) {
            AssemblySource.server => 'Kaynak: Belediye / AFAD listesi (sunucu). ',
            AssemblySource.saved => 'İnternet yok: telefonda saklanan son liste gösteriliyor. ',
            AssemblySource.builtIn => 'İnternet yok: uygulamadaki kayıtlı liste gösteriliyor. ',
          }}Konumun sunucuya gönderilmez, mesafe telefonda hesaplanır. Harita: © OpenStreetMap katkıda bulunanlar.',
          style: text.bodySmall,
        ),
      ],
    );
  }

  void _focus(AssemblyPoint p) {
    try {
      _map.move(LatLng(p.lat, p.lng), 16);
    } catch (_) {}
  }

  Widget _mapView(AssemblyPointsResult data) {
    final me = data.me;
    final center = me != null
        ? LatLng(me.lat, me.lng)
        : data.nearest != null
        ? LatLng(data.nearest!.lat, data.nearest!.lng)
        : const LatLng(City.lat, City.lng);
    return FlutterMap(
      mapController: _map,
      options: MapOptions(initialCenter: center, initialZoom: 14),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.bonanzasoft.sehir_asistan',
          // İnternet yoksa altlık boş kalır, pimler yine görünür.
          errorTileCallback: (_, _, _) {},
        ),
        MarkerLayer(
          markers: [
            for (final (i, p) in data.points.indexed)
              Marker(
                point: LatLng(p.lat, p.lng),
                width: 40,
                height: 40,
                child: Tooltip(
                  message: p.name,
                  child: Icon(
                    Icons.flag_circle_rounded,
                    size: 38,
                    color: i == 0 && me != null
                        ? AppColors.success
                        : AppColors.brand,
                  ),
                ),
              ),
            if (me != null)
              Marker(
                point: LatLng(me.lat, me.lng),
                width: 28,
                height: 28,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.info,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _NearestCard extends StatelessWidget {
  const _NearestCard({required this.point, required this.located});

  final AssemblyPoint point;
  final bool located;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final km = point.distanceKm;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: AppColors.success, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            located ? 'EN YAKIN TOPLANMA ALANI' : 'TOPLANMA ALANI',
            style: text.labelMedium?.copyWith(
              color: AppColors.success,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            point.name,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          Text(
            [
              if (km != null)
                '${formatDistance(km * 1000)} · yürüyerek ~${walkMinutes(km)} dk',
              if (point.neighborhood != null) point.neighborhood!,
              if (point.capacity != null) '${point.capacity} kişilik',
            ].join(' · '),
            style: text.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
              onPressed: () => openWeb(context, point.directionsUrl),
              icon: const Icon(Icons.directions_walk_rounded),
              label: const Text('Yol tarifi'),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Asansör kullanma, binalardan ve elektrik direklerinden uzak yürü.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PointTile extends StatelessWidget {
  const _PointTile({required this.point, required this.onShow});

  final AssemblyPoint point;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) {
    final km = point.distanceKm;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        onTap: onShow,
        leading: const Icon(
          Icons.flag_circle_rounded,
          color: AppColors.brand,
          size: 32,
        ),
        title: Text(point.name),
        subtitle: Text(
          [
            if (km != null) formatDistance(km * 1000),
            if (point.neighborhood != null) point.neighborhood!,
            if (point.capacity != null) '${point.capacity} kişi',
          ].join(' · '),
        ),
        trailing: IconButton(
          tooltip: 'Yol tarifi',
          onPressed: () => openWeb(context, point.directionsUrl),
          icon: const Icon(Icons.directions_rounded, color: AppColors.success),
        ),
      ),
    );
  }
}

/// Ortalama yürüme hızı ~4,5 km/sa (enkaz, kalabalık hesaba katılmaz).
int walkMinutes(double km) => (km / 4.5 * 60).ceil().clamp(1, 999);
