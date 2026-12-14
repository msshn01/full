import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/outages.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

IconData _iconOf(OutageType t) => switch (t) {
      OutageType.electricity => Icons.bolt_rounded,
      OutageType.water => Icons.water_drop_rounded,
      OutageType.gas => Icons.local_fire_department_rounded,
    };

/// "Bugün 10:00 – 14:00", "Yarın 09:00 – 15:00", "Çarşamba 13:00 – 16:00"
String _when(Outage o) => '${TrFormat.dayLabel(o.start)} ${TrFormat.time(o.start)} – ${TrFormat.time(o.end)}';

/// Kesintiler kartı: önce şu an sürenler (canlı nabız rozetiyle), sonra planlılar.
class OutagesCard extends StatelessWidget {
  const OutagesCard({super.key, required this.future});

  final Future<OutagesData> future;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.power_off_rounded,
      title: 'Kesintiler',
      subtitle: 'Elektrik, su ve doğalgaz durumu',
      accent: AppColors.warning,
      child: FutureBuilder<OutagesData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Kesintiler alınıyor…');
          }
          final d = snap.data;
          if (d == null) return const ErrorBlock(message: 'Kesinti bilgisi şu an alınamadı.');
          if (d.items.isEmpty) {
            return const AlertBox(level: StatusLevel.ok, title: 'Bilinen bir kesinti yok');
          }
          final now = DateTime.now();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < d.items.length; i++)
                _OutageRow(
                  d.items[i],
                  ongoing: d.items[i].isOngoing(now),
                  isLast: i == d.items.length - 1,
                ),
              const SourceLine(source: 'Belediye ve dağıtım şirketleri', isSample: true),
            ],
          );
        },
      ),
    );
  }
}

class _OutageRow extends StatelessWidget {
  const _OutageRow(this.o, {required this.ongoing, required this.isLast});

  final Outage o;
  final bool ongoing;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final level = ongoing ? StatusLevel.danger : StatusLevel.warning;

    return Semantics(
      label: '${o.type.label} kesintisi, ${o.area}. ${ongoing ? 'Şu an sürüyor' : 'Planlı'}. '
          '${_when(o)}. Sebep: ${o.reason}.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: isLast ? null : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: level.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: level.color.withValues(alpha: 0.22)),
              ),
              child: Icon(_iconOf(o.type), color: level.color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${o.type.label} kesintisi', style: text.titleSmall),
                      StatusChip(
                        level: level,
                        label: ongoing ? 'Şu an sürüyor' : 'Planlı',
                        live: ongoing,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(o.area, style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    '${_when(o)} · ${o.reason}',
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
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
