import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/pharmacies.dart';
import '../../utils/launch.dart';
import '../../widgets/ui.dart';

/// Nöbetçi eczaneler kartı. Örnek liste + resmî güncel liste düğmesi.
class PharmaciesCard extends StatelessWidget {
  const PharmaciesCard({super.key, required this.future});

  final Future<PharmaciesData> future;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.local_pharmacy_rounded,
      title: 'Nöbetçi eczaneler',
      subtitle: 'Nöbet: ${PharmaciesData.dutyHours}',
      accent: AppColors.success,
      child: FutureBuilder<PharmaciesData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Eczaneler alınıyor…');
          }
          final d = snap.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (d != null)
                for (var i = 0; i < d.items.length; i++)
                  _PharmacyRow(d.items[i], isLast: i == d.items.length - 1),
              const SizedBox(height: 12),
              // Resmî ve güncel liste her zaman bir dokunuş uzakta.
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => openWeb(context, PharmaciesData.officialUrl),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Güncel listeyi e-Devlet\'te aç'),
                ),
              ),
              const SourceLine(source: 'Resmî liste: e-Devlet (TİTCK)', isSample: true),
            ],
          );
        },
      ),
    );
  }
}

class _PharmacyRow extends StatelessWidget {
  const _PharmacyRow(this.p, {required this.isLast});

  final Pharmacy p;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final km = p.distanceKm.toStringAsFixed(1).replaceAll('.', ',');

    return Semantics(
      label: '${p.name}, ${p.address}, merkeze $km kilometre. Haritada göstermek için dokunun.',
      button: true,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => openMap(context, p.lat, p.lng, p.name),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: isLast ? null : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_pharmacy_rounded, color: AppColors.success, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: text.titleSmall),
                    Text(
                      '${p.address} · merkeze $km km',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.map_rounded, color: scheme.primary, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
