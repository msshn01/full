import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/air_quality.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

StatusLevel _levelOf(AqiCategory c) => switch (c) {
      AqiCategory.good => StatusLevel.ok,
      AqiCategory.moderate => StatusLevel.info,
      AqiCategory.sensitive => StatusLevel.warning,
      _ => StatusLevel.danger,
    };

String _num(double v) => v.toStringAsFixed(0);

/// Hava kalitesi kartı: indeks + kategori + öneri + PM2.5/PM10.
class AirQualityCard extends StatelessWidget {
  const AirQualityCard({super.key, required this.future, required this.onRetry});

  final Future<AirQualityData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.air_rounded,
      title: 'Hava kalitesi',
      subtitle: 'Solunan havanın temizliği',
      accent: AppColors.success,
      child: FutureBuilder<AirQualityData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Hava kalitesi alınıyor…');
          }
          final d = snap.data;
          if (snap.hasError || d == null) {
            return ErrorBlock(message: 'Hava kalitesi şu an alınamadı.', onRetry: onRetry);
          }
          final level = _levelOf(d.category);
          final text = Theme.of(context).textTheme;
          final worst = d.worstLaterToday;
          final worstCat = worst == null ? null : AqiCategory.of(worst.aqi);
          final getsWorse = worstCat != null && worstCat.index > d.category.index;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: 'Hava kalitesi indeksi ${d.aqi}, ${d.category.label}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    Container(
                      constraints: const BoxConstraints(minWidth: 72),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: level.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: level.color.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        '${d.aqi}',
                        textAlign: TextAlign.center,
                        style: text.headlineSmall?.copyWith(color: level.color),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Icon(level.icon, color: level.color, size: 28),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(d.category.label, style: text.titleMedium?.copyWith(color: level.color)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(d.category.advice, style: text.bodyLarge),
              if (getsWorse) ...[
                const SizedBox(height: AppSpacing.sm),
                AlertBox(
                  level: _levelOf(worstCat),
                  title: 'Saat ${TrFormat.time(worst!.time)} civarı kötüleşebilir',
                  message: 'Beklenen: ${worstCat.label} (${worst.aqi}). '
                      'Akşam soba ve kalorifer dumanı artınca hava kirlenir.',
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                'PM2,5: ${_num(d.pm25)} μg/m³ · PM10: ${_num(d.pm10)} μg/m³',
                style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              SourceLine(source: 'Open-Meteo', updatedAt: d.updatedAt, isSample: d.isSample),
            ],
          );
        },
      ),
    );
  }
}
