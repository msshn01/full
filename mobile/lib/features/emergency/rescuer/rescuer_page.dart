import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/location/location_service.dart';
import '../../../core/services.dart';
import '../../../utils/launch.dart';
import '../mesh/mesh_codec.dart';
import '../mesh/mesh_protocol.dart';
import '../mesh/mesh_scope.dart';
import '../mesh_widgets.dart';

/// Kurtarıcı ekranı (§8): karttaki yardım kayıtları, "Aldım", yakındaki telefonlar.
class RescuerPage extends StatefulWidget {
  const RescuerPage({super.key});

  @override
  State<RescuerPage> createState() => _RescuerPageState();
}

class _RescuerPageState extends State<RescuerPage> {
  GeoPoint? _me;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final mesh = MeshScope.read(context);
      final loc = ServicesScope.of(context).location;
      unawaited(mesh.refreshList());
      final me = await loc.current();
      if (mounted) setState(() => _me = me);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final text = Theme.of(context).textTheme;
    final list = mesh.records;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kurtarıcı'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Yardım kayıtları'),
              Tab(text: 'Yakındaki telefonlar'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            RefreshIndicator(
              onRefresh: mesh.refreshList,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Text(connectionSummary(mesh), style: text.labelLarge),
                  const SizedBox(height: AppSpacing.sm),
                  if (mesh.listLoading && list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        mesh.isConnected
                            ? 'Bu kartta yardım kaydı yok. Aşağı çekerek yenile.'
                            : 'Kayıtları görmek için karta bağlan.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final r in list) _RecordCard(rec: r, me: _me),
                ],
              ),
            ),
            _NearTab(),
          ],
        ),
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.rec, required this.me});
  final RecLine rec;
  final GeoPoint? me;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final gps = parseGeo(rec.gps);
    final building = parseGeo(rec.buildingLocation);
    final target = gps ?? building;
    String? where;
    if (target != null && me != null) {
      final d = distanceAndBearing(me!.lat, me!.lng, target.lat, target.lng);
      where = '${formatDistance(d.meters)} ${bearingLabel(d.bearing)}';
    }
    final needs = needsFromMask(rec.needs);
    final info = [
      if (rec.people > 0) '${rec.people} kişi',
      if (rec.floor != null) '${rec.floor}. kat',
      minutesAgoLabel(rec.minutesAgo),
      if (rec.hops > 0) '${rec.hops} kart üzerinden',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        side: BorderSide(
          color: rec.status.color.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: () => _showDetail(context),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      rec.name == '-'
                          ? 'İsimsiz (${rec.person})'
                          : displayName(rec.name),
                      style: text.titleMedium,
                    ),
                  ),
                  MeshStatusPill(rec.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(info, style: text.bodySmall),
              if (rec.automatic)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Otomatik: telefon cevap vermiyor',
                    style: text.labelMedium?.copyWith(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              if (needs.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final n in needs)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(n.icon, size: 16),
                        label: Text(n.label),
                      ),
                  ],
                ),
              ],
              if (rec.note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '"${rec.note}"',
                  style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.place_rounded, size: 18),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      gps != null
                          ? 'Telefon GPS${rec.accuracyM > 0 ? ' (±${rec.accuracyM} m)' : ''}${where == null ? '' : ' · $where'}'
                          : building != null
                          ? 'Bina kartının yanı${where == null ? '' : ' · $where'}'
                          : 'Konum yok: kart ${rec.buildingCard}',
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    final mesh = MeshScope.read(context);
    final target = parseGeo(rec.gps) ?? parseGeo(rec.buildingLocation);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                rec.name == '-' ? rec.person : displayName(rec.name),
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              Text(
                'Kişi: ${rec.person}${rec.tcCode == null ? '' : ' · TC kodu ${rec.tcCode}'}',
              ),
              const SizedBox(height: AppSpacing.md),
              if (rec.status.active && rec.status != MeshStatus.ekipYolda)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.copper,
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: () async {
                    final err = await mesh.aldim(rec.person);
                    if (!sheet.mounted) return;
                    Navigator.of(sheet).pop();
                    if (context.mounted) {
                      showMeshResult(
                        context,
                        err,
                        ok: 'Kişiye "Ekip yolda" bildirildi.',
                      );
                    }
                  },
                  icon: const Icon(Icons.directions_run_rounded),
                  label: const Text('Aldım, ekip yolda'),
                ),
              if (target != null) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () =>
                      openMap(context, target.lat, target.lng, 'Yardım kaydı'),
                  icon: const Icon(Icons.map_rounded),
                  label: const Text('Haritada aç'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NearTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final text = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: mesh.refreshNear,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'Kartın yakınında "buradayım" yayını duyulan telefonlar. Bu sadece bir ipucudur, karar değil.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: mesh.nearLoading ? null : mesh.refreshNear,
            icon: const Icon(Icons.radar_rounded),
            label: Text(mesh.nearLoading ? 'Soruluyor…' : 'Yakındakileri sor'),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final s in mesh.near)
            Card(
              child: ListTile(
                leading: Icon(
                  s.moving
                      ? Icons.directions_walk_rounded
                      : Icons.accessibility_new_rounded,
                  color: s.status.color,
                ),
                title: Row(
                  children: [
                    Expanded(child: Text(s.person)),
                    MeshStatusPill(s.status),
                  ],
                ),
                subtitle: Text(
                  '${s.firstMin - s.lastMin > 0 ? '${s.firstMin - s.lastMin} dk\'dır burada' : 'yeni görüldü'}'
                  ' · ${s.moving ? 'hareketli' : 'hareketsiz'} · pil %${s.battery} · sinyal ${s.rssiAvg} dBm',
                ),
              ),
            ),
          if (mesh.near.isEmpty && !mesh.nearLoading)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text(
                'Henüz telefon görülmedi.',
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}
