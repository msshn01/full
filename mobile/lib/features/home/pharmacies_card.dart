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
                for (final p in d.items) _PharmacyRow(p),
              const SizedBox(height: AppSpacing.sm),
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
  const _PharmacyRow(this.p);

  final Pharmacy p;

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
        borderRadius: BorderRadius.circular(12),
        onTap: () => openMap(context, p.lat, p.lng, p.name),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(
            children: [
              const Icon(Icons.local_pharmacy_outlined, color: AppColors.success, size: 28),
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
              Icon(Icons.map_outlined, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
