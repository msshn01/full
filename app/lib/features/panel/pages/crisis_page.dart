import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/city_mode_service.dart';
import '../../../core/models/categories.dart';
import '../../../core/models/city_state.dart';
import '../data/panel_controller.dart';
import '../data/panel_models.dart';
import '../ui/city_map.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Kriz yönetimi: kriz modunu aç/kapat, güvenlik bildirimleri, yardım haritası, toplanma alanları.
class CrisisPage extends StatelessWidget {
  const CrisisPage({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<PanelController>();
    final safety = data.safety;
    final crisisReports = data.openReports
        .where((r) => r.type == ReportTypes.acil || ReportCategories.crisis.containsKey(r.category))
        .length;

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1150;
      final kpis = [
        KpiTile(
          label: 'Güvende',
          value: '${safety.safe}',
          hint: safety.total == 0 ? 'Henüz bildirim yok' : '%${(safety.safe * 100 / safety.total).round()} bildirim',
          tone: Pt.success,
          icon: Icons.verified_user_outlined,
        ),
        KpiTile(
          label: 'Yardım bekliyor',
          value: '${safety.needHelp}',
          hint: 'Konumu haritada',
          tone: safety.needHelp > 0 ? Pt.danger : null,
          icon: Icons.sos_outlined,
        ),
        KpiTile(
          label: 'Açık acil talep',
          value: '$crisisReports',
          hint: 'Enkaz, yaralı, yangın, gaz…',
          icon: Icons.report_outlined,
        ),
        KpiTile(
          label: 'Toplanma alanı',
          value: '${data.assemblyPoints.length}',
          hint: 'Toplam kapasite ${data.assemblyPoints.fold<int>(0, (s, a) => s + (a.capacity ?? 0))}',
          icon: Icons.place_outlined,
        ),
      ];

      final map = PanelCard(
        title: 'Yardım haritası',
        subtitle: 'Yardım isteyenler ve toplanma alanları',
        child: SizedBox(
          height: 440,
          child: CityMap(
            pins: [
              for (final a in data.assemblyPoints)
                MapPin(
                  lat: a.lat,
                  lng: a.lng,
                  color: Pt.success,
                  size: 15,
                  square: true,
                  tooltip: '${a.name}${a.capacity != null ? " · ${a.capacity} kişi" : ""}',
                ),
              for (final p in safety.helpPoints)
                MapPin(
                  lat: p.lat,
                  lng: p.lng,
                  color: Pt.danger,
                  size: 11,
                  tooltip: p.needs.map(ReportCategories.label).join(', '),
                ),
            ],
            legend: const Row(mainAxisSize: MainAxisSize.min, children: [
              LegendItem(color: Pt.danger, label: 'Yardım bekliyor'),
              LegendItem(color: Pt.success, label: 'Toplanma alanı', square: true),
            ]),
          ),
        ),
      );

      final needs = PanelCard(
        title: 'İhtiyaçlar',
        subtitle: 'Yardım isteyenlerin belirttiği',
        child: BarList(
          color: Pt.danger,
          items: [
            for (final e in (safety.needs.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
              (ReportCategories.label(e.key), e.value),
          ],
        ),
      );

      final regions = PanelCard(
        title: 'Mahalle durumu',
        subtitle: 'Yardım bekleyen sayısına göre',
        child: _RegionTable(regions: safety.regions),
      );

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeader(
              title: 'Kriz yönetimi',
              subtitle: 'Kriz modu açılınca bütün telefonlardaki uygulama kriz uygulamasına dönüşür.',
            ),
            const _ModeControl(),
            const SizedBox(height: Pt.gap),
            Row(children: [
              for (var i = 0; i < kpis.length; i++) ...[
                if (i > 0) const SizedBox(width: Pt.gap),
                Expanded(child: kpis[i]),
              ],
            ]),
            const SizedBox(height: Pt.gap),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: map),
                  const SizedBox(width: Pt.gap),
                  Expanded(
                    flex: 2,
                    child: Column(children: [needs, const SizedBox(height: Pt.gap), regions]),
                  ),
                ],
              )
            else ...[
              map,
              const SizedBox(height: Pt.gap),
              needs,
              const SizedBox(height: Pt.gap),
              regions,
            ],
          ],
        ),
      );
    });
  }
}

class _ModeControl extends StatefulWidget {
  const _ModeControl();

  @override
  State<_ModeControl> createState() => _ModeControlState();
}

class _ModeControlState extends State<_ModeControl> {
  static const _presets = {
    'Deprem': 'Deprem oldu. Sakin olun, binadan güvenle çıkın ve en yakın toplanma alanına gidin.',
    'Sel': 'Sel uyarısı. Dere yataklarından ve alt geçitlerden uzak durun, yüksek yerlere çıkın.',
    'Yoğun kar': 'Yoğun kar ve tipi. Zorunlu olmadıkça yola çıkmayın, acil durumda 112\'yi arayın.',
  };

  final _message = TextEditingController(text: _presets['Deprem']);
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _toggle(CityModeService city) async {
    final toCrisis = !city.isCrisis;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(toCrisis ? 'Kriz modu başlatılsın mı?' : 'Normal moda dönülsün mü?'),
        content: SizedBox(
          width: 420,
          child: Text(
            toCrisis
                ? 'Bütün vatandaşların telefonuna bildirim gidecek ve uygulama kriz ekranına geçecek.\n\nMesaj: "${_message.text.trim()}"'
                : 'Uygulama günlük kullanıma döner. Kriz ekranı kapanır.',
            style: const TextStyle(color: Pt.ink2, height: 1.5),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: toCrisis ? Pt.danger : Pt.success),
            onPressed: () => Navigator.pop(c, true),
            child: Text(toCrisis ? 'Kriz modunu başlat' : 'Normal moda dön'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await city.change(toCrisis ? CityMode.crisis : CityMode.normal, message: toCrisis ? _message.text.trim() : null);
      messenger.showSnackBar(SnackBar(
          content: Text(toCrisis ? 'Kriz modu başlatıldı. Bildirimler gönderiliyor.' : 'Normal moda dönüldü.')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e.statusCode == 401 || e.statusCode == 403
              ? 'Yetki hatası: panel anahtarı (ADMIN_KEY) yanlış.'
              : 'Mod değiştirilemedi: ${e.message}')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Sunucuya ulaşılamadı. Mod değişmedi.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final city = context.watch<CityModeService>();
    final crisis = city.isCrisis;
    final t = Theme.of(context).textTheme;
    return Surface(
      color: crisis ? Pt.dangerSoft : Pt.surface,
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: crisis ? Pt.danger : Pt.successSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(crisis ? Icons.warning_amber_rounded : Icons.shield_outlined,
                color: crisis ? Colors.white : Pt.success),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ŞEHİR MODU', style: t.labelSmall),
                const SizedBox(height: 3),
                Text(
                  city.offline ? 'Bilinmiyor' : (crisis ? 'Kriz modu aktif' : 'Normal'),
                  style: t.titleLarge?.copyWith(color: crisis ? Pt.danger : Pt.ink, fontSize: 20),
                ),
                const SizedBox(height: 4),
                Text(
                  city.offline
                      ? 'Sunucuya ulaşılamıyor. Mod değiştirmek için sunucunun açık olması gerekir.'
                      : crisis
                          ? (city.state.message ?? 'Kriz mesajı yok.')
                          : 'Uygulama günlük kullanımda. Afet anında buradan kriz modunu başlatın.',
                  style: t.bodyMedium?.copyWith(color: Pt.ink2),
                ),
                if (city.state.updatedAt != null) ...[
                  const SizedBox(height: 6),
                  Text('Son değişiklik: ${formatDate(city.state.updatedAt)}',
                      style: t.bodySmall?.copyWith(color: Pt.ink3)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!crisis) ...[
                  Row(children: [
                    const Text('Hazır mesaj:', style: TextStyle(fontSize: 12.5, color: Pt.ink3)),
                    const SizedBox(width: 8),
                    for (final e in _presets.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(e.key),
                          visualDensity: VisualDensity.compact,
                          labelStyle: const TextStyle(fontSize: 12.5, color: Pt.ink2),
                          backgroundColor: Pt.surface,
                          side: const BorderSide(color: Pt.border),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                          onPressed: () => setState(() => _message.text = e.value),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _message,
                    minLines: 2,
                    maxLines: 3,
                    enabled: !_busy,
                    decoration: const InputDecoration(labelText: 'Vatandaşlara gidecek mesaj'),
                  ),
                  const SizedBox(height: 10),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: crisis ? Pt.success : Pt.danger,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                    onPressed: _busy || city.offline ? null : () => _toggle(city),
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Icon(crisis ? Icons.check_circle_outline : Icons.warning_amber_rounded, size: 18),
                    label: Text(crisis ? 'Krizi sonlandır, normale dön' : 'Kriz modunu başlat'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RegionTable extends StatelessWidget {
  const _RegionTable({required this.regions});

  final List<RegionSafety> regions;

  @override
  Widget build(BuildContext context) {
    if (regions.isEmpty) return const EmptyState(icon: Icons.location_city_outlined, text: 'Mahalle verisi yok.');
    const head = TextStyle(fontSize: 11.5, color: Pt.ink3, fontWeight: FontWeight.w600, letterSpacing: 0.3);
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Expanded(child: Text('MAHALLE', style: head)),
            SizedBox(width: 80, child: Text('GÜVENDE', style: head, textAlign: TextAlign.right)),
            SizedBox(width: 90, child: Text('YARDIM', style: head, textAlign: TextAlign.right)),
          ]),
        ),
        const Divider(),
        for (final r in regions.take(8))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Pt.border))),
            child: Row(children: [
              Expanded(child: Text(r.name, style: const TextStyle(fontSize: 13))),
              SizedBox(
                width: 80,
                child: Text('${r.safe}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 13, color: Pt.ink2, fontFeatures: Pt.tabular)),
              ),
              SizedBox(
                width: 90,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: r.needHelp == 0
                      ? const Text('0', style: TextStyle(fontSize: 13, color: Pt.ink3))
                      : Pill(label: '${r.needHelp}', color: Pt.danger),
                ),
              ),
            ]),
          ),
      ],
    );
  }
}
