import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/city_mode_service.dart';
import '../../../core/models/categories.dart';
import '../../../core/models/report.dart';
import '../data/panel_controller.dart';
import '../panel_page.dart';
import '../ui/city_map.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Genel bakış: sayılar, ihbar haritası, acil kuyruk, dağılımlar.
class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final data = context.watch<PanelController>();
    final crisis = context.watch<CityModeService>().isCrisis;
    final nav = context.read<PanelNav>();

    if (data.loading) return const Center(child: CircularProgressIndicator(strokeWidth: 2));

    final open = data.openReports;
    final urgent = data.urgentQueue;
    final inProgress = data.reports.where((r) => r.status == ReportStatuses.inProgress).length;

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 1150;
      final kpis = [
        KpiTile(
          label: 'Açık ihbar',
          value: '${open.length}',
          hint: '$inProgress tanesi işlemde',
          icon: Icons.inbox_outlined,
        ),
        KpiTile(
          label: 'Yüksek aciliyet (4-5)',
          value: '${urgent.length}',
          hint: urgent.isEmpty ? 'Bekleyen acil ihbar yok' : 'En eskisi ${timeAgo(_oldest(urgent))}',
          tone: urgent.isEmpty ? null : Pt.danger,
          icon: Icons.priority_high_rounded,
        ),
        KpiTile(
          label: 'Bugün gelen',
          value: '${data.todayCount}',
          hint: 'Toplam ${data.reports.length} kayıt',
          icon: Icons.today_outlined,
        ),
        KpiTile(
          label: crisis ? 'Yardım bekleyen' : 'Çözüm oranı',
          value: crisis ? '${data.safety.needHelp}' : '%${(data.resolvedRatio * 100).round()}',
          hint: crisis ? '${data.safety.safe} kişi güvende' : 'Çözülen / tüm ihbarlar',
          tone: crisis ? Pt.danger : Pt.success,
          icon: crisis ? Icons.sos_outlined : Icons.task_alt,
        ),
      ];

      final map = PanelCard(
        title: 'İhbar haritası',
        subtitle: 'Açık ihbarlar, renk aciliyeti gösterir',
        trailing: TextButton(onPressed: () => nav.go(PanelSection.reports), child: const Text('İhbarlara git')),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: SizedBox(
          height: 400,
          child: CityMap(
            pins: [
              for (final r in open)
                MapPin(
                  lat: r.lat,
                  lng: r.lng,
                  color: Pt.urgency(r.urgency),
                  size: 10.0 + r.urgency * 1.5,
                  tooltip: '${ReportCategories.label(r.category)} · ${r.neighborhood ?? ""}',
                  onTap: () => nav.go(PanelSection.reports, reportId: r.id),
                ),
            ],
            legend: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final u in [5, 4, 3, 2]) LegendItem(color: Pt.urgency(u), label: 'Aciliyet $u'),
            ]),
          ),
        ),
      );

      final queue = PanelCard(
        title: 'Acil kuyruk',
        subtitle: 'Aciliyet 4-5, en eski önce',
        trailing: Pill(label: '${urgent.length}', color: urgent.isEmpty ? Pt.ink3 : Pt.danger),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: SizedBox(
          height: 408,
          child: urgent.isEmpty
              ? const EmptyState(icon: Icons.check_circle_outline, text: 'Bekleyen acil ihbar yok.')
              : ListView.separated(
                  itemCount: urgent.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (_, i) => _QueueRow(
                    report: urgent[i],
                    onTap: () => nav.go(PanelSection.reports, reportId: urgent[i].id),
                  ),
                ),
        ),
      );

      final categories = PanelCard(
        title: 'Kategoriye göre',
        subtitle: 'Açık ihbarlar',
        child: BarList(items: [
          for (final (k, v) in data.countBy(open, (r) => r.category)) (ReportCategories.label(k), v),
        ]),
      );
      final neighborhoods = PanelCard(
        title: 'Mahalleye göre',
        subtitle: 'En çok ihbar gelen yerler',
        child: BarList(
          color: const Color(0xFF5B6B7F),
          items: data.countBy(open, (r) => r.neighborhood ?? 'Bilinmiyor'),
        ),
      );
      final departments = PanelCard(
        title: 'Birim iş yükü',
        subtitle: 'Açık ihbarların yönlendirildiği birimler',
        child: BarList(
          color: const Color(0xFF7A8F6A),
          items: data.countBy(open, (r) => r.department ?? 'Atanmadı'),
        ),
      );

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'Genel bakış',
              subtitle: _greeting(),
            ),
            _grid(kpis, wide ? 4 : 2),
            const SizedBox(height: Pt.gap),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: map),
                  const SizedBox(width: Pt.gap),
                  Expanded(flex: 2, child: queue),
                ],
              )
            else ...[
              map,
              const SizedBox(height: Pt.gap),
              queue,
            ],
            const SizedBox(height: Pt.gap),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: categories),
                  const SizedBox(width: Pt.gap),
                  Expanded(child: neighborhoods),
                  const SizedBox(width: Pt.gap),
                  Expanded(child: departments),
                ],
              )
            else ...[
              categories,
              const SizedBox(height: Pt.gap),
              neighborhoods,
              const SizedBox(height: Pt.gap),
              departments,
            ],
          ],
        ),
      );
    });
  }

  static Widget _grid(List<Widget> children, int columns) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.sublist(i, (i + columns).clamp(0, children.length));
      rows.add(Row(
        children: [
          for (var j = 0; j < slice.length; j++) ...[
            if (j > 0) const SizedBox(width: Pt.gap),
            Expanded(child: slice[j]),
          ],
        ],
      ));
      if (i + columns < children.length) rows.add(const SizedBox(height: Pt.gap));
    }
    return Column(children: rows);
  }

  static DateTime? _oldest(List<Report> list) => list
      .map((r) => r.createdAt)
      .whereType<DateTime>()
      .fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);

  static String _greeting() {
    final now = DateTime.now();
    const days = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
    const months = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık'
    ];
    return '${now.day} ${months[now.month - 1]} ${now.year}, ${days[now.weekday - 1]} · Şehrin anlık durumu';
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.report, required this.onTap});

  final Report report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: UrgencyMeter(report.urgency)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(ReportCategories.label(report.category),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                      ),
                      Text(timeAgo(report.createdAt), style: const TextStyle(color: Pt.ink3, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(report.description ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Pt.ink2, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('${report.neighborhood ?? "—"} · ${report.department ?? "Birim atanmadı"}',
                          style: const TextStyle(color: Pt.ink3, fontSize: 12)),
                      const Spacer(),
                      StatusChip(report.status),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
