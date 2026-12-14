import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/briefing.dart';

/// "Günün özeti": sunucunun (Temel) hava, yol, duyuru ve ihbarlardan ürettiği kısa özet.
/// Sunucuya ulaşılamazsa hiç görünmez; ana sayfanın geri kalanı yerel veriyle çalışır.
class BriefingCard extends StatelessWidget {
  const BriefingCard({super.key, required this.future});

  final Future<Briefing?> future;

  static IconData iconFor(String kind) => switch (kind.toUpperCase()) {
    'WEATHER' => Icons.wb_sunny_rounded,
    'ROAD' => Icons.directions_car_rounded,
    'OUTAGE' => Icons.bolt_rounded,
    'ANNOUNCEMENT' => Icons.campaign_rounded,
    'EARTHQUAKE' => Icons.waves_rounded,
    'REPORTS' => Icons.report_rounded,
    _ => Icons.info_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Briefing?>(
      future: future,
      builder: (context, snap) {
        final b = snap.data;
        return AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: b == null
              ? const SizedBox(width: double.infinity)
              : _BriefingBody(b),
        );
      },
    );
  }
}

class _BriefingBody extends StatelessWidget {
  const _BriefingBody(this.b);

  final Briefing b;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          border: Border.all(
            color: AppColors.alpineTeal.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.alpineTeal,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text('Günün özeti', style: text.titleMedium)),
                Flexible(
                  child: Text(
                    b.byAi ? 'Yapay zekâ özeti' : 'Otomatik özet',
                    textAlign: TextAlign.end,
                    style: text.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(b.summary, style: text.bodyLarge),
            if (b.highlights.length > 1) ...[
              const SizedBox(height: 8),
              for (final (kind, line) in b.highlights.take(4))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        BriefingCard.iconFor(kind),
                        size: 20,
                        color: AppColors.alpineTeal,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(line, style: text.bodyMedium)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
