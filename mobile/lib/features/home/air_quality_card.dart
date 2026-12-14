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

/// Hava kalitesi kartı: görsel HKİ barı + indeks + kategori + öneri + PM2.5/PM10.
class AirQualityCard extends StatelessWidget {
  const AirQualityCard({super.key, required this.future, required this.onRetry});

  final Future<AirQualityData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.air_rounded,
      title: 'Hava kalitesi',
      subtitle: 'Solunan havanın temizliği (HKİ)',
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
          final scheme = Theme.of(context).colorScheme;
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
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: level.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: level.color.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        '${d.aqi}',
                        textAlign: TextAlign.center,
                        style: text.headlineSmall?.copyWith(color: level.color),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusChip(level: level, label: d.category.label),
                          const SizedBox(height: 6),
                          Text(
                            'PM2,5: ${_num(d.pm25)} μg/m³ · PM10: ${_num(d.pm10)} μg/m³',
                            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _AqiScaleBar(aqi: d.aqi, indicatorColor: level.color),
              const SizedBox(height: 10),
              Text(d.category.advice, style: text.bodyMedium),
              if (getsWorse) ...[
                const SizedBox(height: AppSpacing.sm),
                AlertBox(
                  level: _levelOf(worstCat),
                  title: 'Saat ${TrFormat.time(worst!.time)} civarı kötüleşebilir',
                  message: 'Beklenen: ${worstCat.label} (${worst.aqi}). '
                      'Akşam soba ve kalorifer dumanı artınca hava kirlenir.',
                ),
              ],
              SourceLine(source: 'Open-Meteo', updatedAt: d.updatedAt, isSample: d.isSample),
            ],
          );
        },
      ),
    );
  }
}

/// Renkli 5 kademeli HKİ gösterge çubuğu.
class _AqiScaleBar extends StatelessWidget {
  const _AqiScaleBar({required this.aqi, required this.indicatorColor});

  final int aqi;
  final Color indicatorColor;

  @override
  Widget build(BuildContext context) {
    final ratio = (aqi / 250).clamp(0.03, 0.97);
    return LayoutBuilder(
      builder: (context, constraints) {
        final markerLeft = (constraints.maxWidth - 14) * ratio;
        return SizedBox(
          height: 18,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.success,
                      Color(0xFF0E8A72),
                      Color(0xFFF59E0B),
                      Color(0xFFE65100),
                      AppColors.danger,
                    ],
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                left: markerLeft,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: indicatorColor, width: 3.5),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
