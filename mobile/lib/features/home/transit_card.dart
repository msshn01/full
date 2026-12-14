import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/transit.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

/// Toplu taşıma kartı: her hat için sonraki iki sefer.
class TransitCard extends StatelessWidget {
  const TransitCard({super.key, required this.future});

  final Future<TransitData> future;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.directions_bus_rounded,
      title: 'Toplu taşıma',
      subtitle: 'Belediye otobüsleri · sonraki seferler',
      accent: const Color(0xFF1565C0),
      child: FutureBuilder<TransitData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Sefer saatleri alınıyor…');
          }
          final d = snap.data;
          if (d == null) return const ErrorBlock(message: 'Sefer saatleri şu an alınamadı.');
          final now = DateTime.now();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final l in d.lines) _LineRow(l, now: now),
              const SourceLine(source: 'Belediye ulaşım tarifesi', isSample: true),
            ],
          );
        },
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow(this.l, {required this.now});

  final BusLine l;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final next = l.nextDepartures(now);
    final nextText = next.isEmpty
        ? 'Bugünkü seferler bitti. İlk sefer ${formatClock(l.first)}'
        : 'Sonraki: ${next.map(TrFormat.time).join(' · ')}';
    final minutes = next.isEmpty ? null : next.first.difference(now).inMinutes;

    return Semantics(
      label: '${l.code} numaralı hat, ${l.name}. $nextText'
          '${minutes != null ? ', ilk otobüse $minutes dakika' : ''}.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFF1565C0), borderRadius: BorderRadius.circular(12)),
              child: Text(l.code, style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.name, style: text.titleSmall),
                  Text(l.route, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(nextText, style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                      if (minutes != null)
                        StatusChip(
                          level: minutes <= 5 ? StatusLevel.warning : StatusLevel.info,
                          label: minutes == 0 ? 'Şimdi' : '$minutes dk',
                        ),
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
