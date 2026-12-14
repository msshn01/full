import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/roads.dart';
import '../../utils/launch.dart';
import '../../widgets/ui.dart';

StatusLevel _levelOf(RoadStatus s) => switch (s) {
      RoadStatus.open => StatusLevel.ok,
      RoadStatus.caution => StatusLevel.warning,
      RoadStatus.closed => StatusLevel.danger,
    };

/// Yol ve geçit durumu kartı (Sakaltutan, Kızıldağ, Kemah yolu, D100).
class RoadsCard extends StatelessWidget {
  const RoadsCard({super.key, required this.future, required this.onRetry});

  final Future<RoadsData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.directions_car_rounded,
      title: 'Yol ve geçit durumu',
      subtitle: 'Sakaltutan, Kızıldağ ve ana arterler',
      accent: AppColors.roadAccent,
      child: FutureBuilder<RoadsData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Yol durumu alınıyor…');
          }
          final d = snap.data;
          if (snap.hasError || d == null) {
            return ErrorBlock(message: 'Yol durumu şu an alınamadı.', onRetry: onRetry);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < d.roads.length; i++)
                _RoadRow(d.roads[i], isLast: i == d.roads.length - 1),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => callNumber(context, RoadsData.hotline),
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Karayolları 159\'u ara'),
                ),
              ),
              const SourceLine(source: 'Karayolları verisi yok · kar/buzlanma kuralı canlı', isSample: true),
            ],
          );
        },
      ),
    );
  }
}

class _RoadRow extends StatelessWidget {
  const _RoadRow(this.r, {required this.isLast});

  final Road r;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final level = _levelOf(r.status);

    return Semantics(
      label: '${r.name}, ${r.route}: ${r.status.label}. ${r.note}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: isLast ? null : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (r.isPass) ...[
                            Icon(Icons.landscape_rounded, size: 19, color: AppColors.roadAccent),
                            const SizedBox(width: 6),
                          ],
                          Flexible(child: Text(r.name, style: text.titleSmall)),
                        ],
                      ),
                      Text(r.route, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                StatusChip(
                  level: level,
                  label: r.status.label,
                  live: r.status == RoadStatus.closed,
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              r.note,
              style: text.bodyMedium?.copyWith(
                color: r.status == RoadStatus.open ? scheme.onSurfaceVariant : level.color,
                fontWeight: r.status == RoadStatus.open ? null : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
