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
      subtitle: 'Bu hafta Erzincan\'da',
      accent: AppColors.eventAccent,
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
              Text('Semt pazarları', style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 6),
              if (todayMarkets.isEmpty && tomorrowMarkets.isEmpty)
                Text('Bugün ve yarın kurulan pazar yok.', style: text.bodyMedium),
              for (final m in todayMarkets) _MarketRow(m, when: 'Bugün'),
              for (final m in tomorrowMarkets) _MarketRow(m, when: 'Yarın'),
              const SizedBox(height: AppSpacing.md),
              Text('Yaklaşan etkinlikler', style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              for (var i = 0; i < d.events.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: i == d.events.length - 1
                      ? null
                      : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
                  child: Row(
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 68),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.eventAccent.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.eventAccent.withValues(alpha: 0.2)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              TrFormat.dayLabel(d.events[i].start, now: now),
                              style: text.labelMedium?.copyWith(color: AppColors.eventAccent, fontSize: 12),
                            ),
                            Text(
                              TrFormat.time(d.events[i].start),
                              style: text.titleSmall?.copyWith(color: AppColors.eventAccent),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.events[i].title, style: text.titleSmall),
                            Text(
                              '${d.events[i].category} · ${d.events[i].place}',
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
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.eventAccent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.storefront_rounded, color: AppColors.eventAccent, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text('$when: ${m.name} — ${m.place} (${m.hours})', style: text.bodyMedium),
          ),
        ],
      ),
    );
  }
}
