import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../data/transit.dart';
import '../../core/services.dart';
import '../../utils/launch.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';
import 'transit_map.dart';
import 'transit_operations.dart';

/// Toplu taşıma kartı: interaktif Erzincan hat haritası + seçilebilir hat listesi
/// + her hattın açılır durak zaman çizelgesi ve sonraki seferleri.
class TransitCard extends StatefulWidget {
  const TransitCard({super.key, required this.future});

  final Future<TransitData> future;

  @override
  State<TransitCard> createState() => _TransitCardState();
}

class _TransitCardState extends State<TransitCard> {
  String? _selectedCode;
  BusStop? _focusStop;

  void _selectLine(String? code) {
    setState(() {
      _selectedCode = code;
      _focusStop = null;
    });
  }

  void _focusOnStop(BusLine line, BusStop stop) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedCode = line.code;
      _focusStop = stop;
    });
  }

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.directions_bus_rounded,
      title: 'Toplu taşıma',
      subtitle: 'Erzincan otobüs hatları, harita ve seferler',
      accent: AppColors.transitAccent,
      child: FutureBuilder<TransitData>(
        future: widget.future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Sefer saatleri ve harita alınıyor…');
          }
          final d = snap.data;
          if (d == null) return const ErrorBlock(message: 'Sefer saatleri şu an alınamadı.');
          final now = DateTime.now();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TransitOperations(load: (demo) => ServicesScope.of(context).api.get('/api/transit/operations?demo=$demo')),
              ErzincanTransitMap(
                lines: d.lines,
                selectedLineCode: _selectedCode,
                onSelectLine: _selectLine,
                focusStop: _focusStop,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Hatlar ve seferler (duraklar için dokunun)',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < d.lines.length; i++)
                _LineRow(
                  d.lines[i],
                  now: now,
                  selected: _selectedCode == d.lines[i].code,
                  isLast: i == d.lines.length - 1,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _selectLine(_selectedCode == d.lines[i].code ? null : d.lines[i].code);
                  },
                  onSelectStop: (stop) => _focusOnStop(d.lines[i], stop),
                ),
              const SourceLine(source: 'Belediye ulaşım tarifesi · tahmini konum', isSample: true),
            ],
          );
        },
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow(
    this.l, {
    required this.now,
    required this.selected,
    required this.isLast,
    required this.onTap,
    required this.onSelectStop,
  });

  final BusLine l;
  final DateTime now;
  final bool selected;
  final bool isLast;
  final VoidCallback onTap;
  final ValueChanged<BusStop> onSelectStop;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final lineColor = Color(l.colorValue);
    final next = l.nextDepartures(now);
    final nextText = next.isEmpty
        ? 'Bugünkü seferler bitti. İlk sefer ${formatClock(l.first)}'
        : 'Sonraki: ${next.map(TrFormat.time).join(' · ')}';
    final minutes = next.isEmpty ? null : next.first.difference(now).inMinutes;

    return Semantics(
      label: '${l.code} numaralı hat, ${l.name}. $nextText'
          '${minutes != null ? ', ilk otobüse $minutes dakika' : ''}.',
      button: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: EdgeInsets.only(bottom: isLast ? 0 : 8),
        decoration: BoxDecoration(
          color: selected ? lineColor.withValues(alpha: 0.06) : scheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? lineColor.withValues(alpha: 0.45) : scheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: lineColor,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: lineColor.withValues(alpha: 0.28),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Text(
                          l.code,
                          style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(l.name, style: text.titleSmall)),
                                AnimatedRotation(
                                  turns: selected ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 220),
                                  child: Icon(Icons.expand_more_rounded, color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                            Text(l.route, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(nextText, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                                if (minutes != null)
                                  StatusChip(
                                    level: minutes <= 5 ? StatusLevel.warning : StatusLevel.info,
                                    label: minutes == 0 ? 'Şimdi' : '$minutes dk',
                                    live: minutes <= 5,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: !selected || l.stops.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Divider(color: lineColor.withValues(alpha: 0.22)),
                            const SizedBox(height: 6),
                            Text(
                              'Duraklar (${formatClock(l.first)} – ${formatClock(l.last)} · her ${l.everyMinutes} dk)',
                              style: text.bodySmall?.copyWith(
                                color: lineColor,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (var i = 0; i < l.stops.length; i++)
                              _StopTimelineItem(
                                stop: l.stops[i],
                                color: lineColor,
                                isFirst: i == 0,
                                isLast: i == l.stops.length - 1,
                                onFocusMap: () => onSelectStop(l.stops[i]),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StopTimelineItem extends StatelessWidget {
  const _StopTimelineItem({
    required this.stop,
    required this.color,
    required this.isFirst,
    required this.isLast,
    required this.onFocusMap,
  });

  final BusStop stop;
  final Color color;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onFocusMap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onFocusMap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  Container(
                    width: 2.5,
                    height: 8,
                    color: isFirst ? Colors.transparent : color.withValues(alpha: 0.45),
                  ),
                  Container(
                    width: isFirst || isLast ? 12 : 9,
                    height: isFirst || isLast ? 12 : 9,
                    decoration: BoxDecoration(
                      color: isFirst || isLast ? color : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2.5),
                    ),
                  ),
                  Container(
                    width: 2.5,
                    height: 8,
                    color: isLast ? Colors.transparent : color.withValues(alpha: 0.45),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(stop.name, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (stop.landmark != null)
                    Text(
                      stop.landmark!,
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 12),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Haritada yol tarifi',
              visualDensity: VisualDensity.compact,
              onPressed: () => openMap(context, stop.lat, stop.lng, stop.name),
              icon: Icon(Icons.directions_rounded, size: 19, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
