import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/events.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

/// Etkinlikler ve semt pazarları kartı.
class EventsCard extends StatelessWidget {
  const EventsCard({super.key, required this.future});

  final Future<EventsData> future;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.event_rounded,
      title: 'Etkinlikler ve pazarlar',
      subtitle: 'Bu hafta şehirde',
      accent: const Color(0xFF8E24AA),
      child: FutureBuilder<EventsData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Etkinlikler alınıyor…');
          }
          final d = snap.data;
          if (d == null) return const ErrorBlock(message: 'Etkinlikler şu an alınamadı.');
          final text = Theme.of(context).textTheme;
          final scheme = Theme.of(context).colorScheme;
          final now = DateTime.now();
          final todayMarkets = d.marketsOn(now);
          final tomorrowMarkets = d.marketsOn(now.add(const Duration(days: 1)));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Semt pazarları', style: text.titleSmall),
              const SizedBox(height: 4),
              if (todayMarkets.isEmpty && tomorrowMarkets.isEmpty)
                Text('Bugün ve yarın kurulan pazar yok.', style: text.bodyMedium),
              for (final m in todayMarkets) _MarketRow(m, when: 'Bugün'),
              for (final m in tomorrowMarkets) _MarketRow(m, when: 'Yarın'),
              const SizedBox(height: AppSpacing.md),
              Text('Yaklaşan etkinlikler', style: text.titleSmall),
              for (final e in d.events)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
                  child: Row(
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 64),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(TrFormat.dayLabel(e.start, now: now), style: text.labelMedium),
                            Text(TrFormat.time(e.start), style: text.titleSmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.title, style: text.titleSmall),
                            Text(
                              '${e.category} · ${e.place}',
                              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SourceLine(source: 'Belediye etkinlik takvimi', isSample: true),
            ],
          );
        },
      ),
    );
  }
}

class _MarketRow extends StatelessWidget {
  const _MarketRow(this.m, {required this.when});

  final Market m;
  final String when;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.storefront_rounded, color: Color(0xFF8E24AA)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text('$when: ${m.name} — ${m.place} (${m.hours})', style: text.bodyMedium),
          ),
        ],
      ),
    );
  }
}
