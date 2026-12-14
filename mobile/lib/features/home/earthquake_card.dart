import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/earthquakes.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

/// Büyüklüğe göre seviye: < 3 hafif, 3–3.9 orta, 4–4.9 dikkat, ≥ 5 tehlike.
StatusLevel _levelOf(double m) {
  if (m >= 5) return StatusLevel.danger;
  if (m >= 4) return StatusLevel.warning;
  if (m >= 3) return StatusLevel.info;
  return StatusLevel.ok;
}

String _mag(double m) => m.toStringAsFixed(1).replaceAll('.', ',');

/// Son depremler kartı: Erzincan çevresi + Türkiye geneli (M ≥ 4).
class EarthquakeCard extends StatelessWidget {
  const EarthquakeCard({super.key, required this.future, required this.onRetry});

  final Future<EarthquakeData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.waves_rounded,
      title: 'Son depremler',
      subtitle: 'Son 7 gün · büyüklük 2 ve üzeri',
      accent: AppColors.crisis,
      child: FutureBuilder<EarthquakeData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Depremler alınıyor…');
          }
          final data = snap.data;
          if (snap.hasError || data == null) {
            return ErrorBlock(message: 'Deprem bilgisi şu an alınamadı.', onRetry: onRetry);
          }
          final alert = data.recentNearAlert;
          final near = data.near.take(5).toList();
          final big = data.significant.take(3).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (alert != null) ...[
                AlertBox(
                  level: StatusLevel.danger,
                  title: 'Yakında ${_mag(alert.magnitude)} büyüklüğünde deprem',
                  message: '${alert.place}, ${TrFormat.ago(alert.time)}. '
                      'Artçılara karşı dikkatli olun, hasarlı binalara girmeyin.',
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              _Title('Erzincan çevresi (${EarthquakeData.nearRadiusKm.round()} km)'),
              if (near.isEmpty)
                const _Empty('Son 7 günde Erzincan çevresinde deprem kaydedilmedi.')
              else
                for (final q in near) _QuakeRow(q),
              const SizedBox(height: AppSpacing.md),
              const _Title('Türkiye geneli (4 ve üzeri)'),
              if (big.isEmpty)
                const _Empty('Son 7 günde 4 ve üzeri deprem olmadı.')
              else
                for (final q in big) _QuakeRow(q, showDistance: true),
              SourceLine(source: 'AFAD', updatedAt: data.updatedAt, isSample: data.isSample),
            ],
          );
        },
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
          ],
        ),
      );
}

class _QuakeRow extends StatelessWidget {
  const _QuakeRow(this.q, {this.showDistance = false});

  final Earthquake q;
  final bool showDistance;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final level = _levelOf(q.magnitude);
    final distance = '${q.distanceKm.round()} km uzakta';

    return Semantics(
      label: '${_mag(q.magnitude)} büyüklüğünde deprem, ${q.place}, ${TrFormat.ago(q.time)}, '
          '$distance, derinlik ${q.depthKm.round()} kilometre',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(
          children: [
            // Büyüklük rozeti: renk + sayı (renk tek başına anlam taşımaz)
            Container(
              constraints: const BoxConstraints(minWidth: 60),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: level.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: level.color.withValues(alpha: 0.5)),
              ),
              child: Text(
                _mag(q.magnitude),
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(color: level.color, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(q.place, style: text.titleSmall),
                  Text(
                    '${TrFormat.ago(q.time)} · $distance',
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
