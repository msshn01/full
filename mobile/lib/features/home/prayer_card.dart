import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/prayer_times.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

String _remaining(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return '$m dk';
  return m == 0 ? '$h sa' : '$h sa $m dk';
}

/// Namaz vakitleri kartı: sıradaki vakit + kalan süre büyük, 6 vakit altta.
class PrayerCard extends StatefulWidget {
  const PrayerCard({super.key, required this.future, required this.onRetry});

  final Future<PrayerTimesData> future;
  final VoidCallback onRetry;

  @override
  State<PrayerCard> createState() => _PrayerCardState();
}

class _PrayerCardState extends State<PrayerCard> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Kalan süre dakikada bir güncellensin.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() => _now = DateTime.now()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.mosque_rounded,
      title: 'Namaz vakitleri',
      subtitle: 'Erzincan · Diyanet hesaplaması',
      accent: const Color(0xFF00695C),
      child: FutureBuilder<PrayerTimesData>(
        future: widget.future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Vakitler alınıyor…');
          }
          final d = snap.data;
          if (snap.hasError || d == null) {
            return ErrorBlock(message: 'Vakitler şu an alınamadı.', onRetry: widget.onRetry);
          }
          final text = Theme.of(context).textTheme;
          final scheme = Theme.of(context).colorScheme;
          final next = d.next(_now);
          final left = next.time.difference(_now);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: '${next.name} vaktine ${_remaining(left)} kaldı, saat ${TrFormat.time(next.time)}',
                excludeSemantics: true,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sıradaki: ${next.name}', style: text.titleMedium?.copyWith(color: scheme.onPrimaryContainer)),
                      Text(
                        '${TrFormat.time(next.time)} · ${_remaining(left)} kaldı',
                        style: text.headlineSmall?.copyWith(color: scheme.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final t in d.times) _TimeChip(t, isNext: t.name == next.name, passed: t.time.isBefore(_now)),
                ],
              ),
              SourceLine(source: 'Aladhan (Diyanet yöntemi)', updatedAt: d.updatedAt, isSample: d.isSample),
            ],
          );
        },
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip(this.t, {required this.isNext, required this.passed});

  final PrayerTime t;
  final bool isNext;
  final bool passed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // Sıradaki vakit koyu zeminde: yazı da zemine uygun kontrast renginde olmalı.
    final fg = isNext ? scheme.onPrimaryContainer : (passed ? scheme.onSurfaceVariant : scheme.onSurface);

    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isNext ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: isNext ? Border.all(color: scheme.primary, width: 2) : null,
      ),
      child: Column(
        children: [
          Text(t.name, style: text.labelMedium?.copyWith(color: fg)),
          Text(TrFormat.time(t.time), style: text.titleMedium?.copyWith(color: fg)),
        ],
      ),
    );
  }
}
