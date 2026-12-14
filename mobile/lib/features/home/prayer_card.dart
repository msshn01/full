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

/// Namaz vakitleri kartı: sıradaki vakit + kalan süre vurgulu, 6 vakit düzenli kutularda.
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
    // Kalan süre 30 saniyede bir güncellensin.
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
      accent: AppColors.prayerAccent,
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
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0A4F4B), AppColors.prayerAccent],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sıradaki vakit · ${next.name}',
                              style: text.labelMedium?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${TrFormat.time(next.time)} · ${_remaining(left)} kaldı',
                              style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.schedule_rounded, color: Colors.white, size: 24),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
    final fg = isNext ? AppColors.prayerAccent : (passed ? scheme.onSurfaceVariant : scheme.onSurface);

    return Container(
      constraints: const BoxConstraints(minWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: isNext ? AppColors.prayerAccent.withValues(alpha: 0.10) : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isNext ? AppColors.prayerAccent : scheme.outlineVariant,
          width: isNext ? 1.8 : 1,
        ),
      ),
      child: Column(
        children: [
          Text(t.name, style: text.labelMedium?.copyWith(color: fg, fontSize: 12.5)),
          const SizedBox(height: 2),
          Text(TrFormat.time(t.time), style: text.titleMedium?.copyWith(color: fg)),
        ],
      ),
    );
  }
}
