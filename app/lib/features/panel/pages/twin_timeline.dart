import 'package:flutter/material.dart';

import '../data/twin_models.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Dijital ikizin zaman çubuğu: geçmişe kaydır ya da oynat. [at] null ise canlı.
class TwinTimelineBar extends StatefulWidget {
  const TwinTimelineBar({
    super.key,
    required this.timeline,
    required this.at,
    required this.playing,
    required this.rangeHours,
    required this.onSeek,
    required this.onPlayPause,
    required this.onRange,
    required this.onLive,
  });

  final TwinTimeline? timeline;
  final DateTime? at;
  final bool playing;
  final int rangeHours;

  /// null: canlı.
  final ValueChanged<DateTime?> onSeek;
  final VoidCallback onPlayPause;
  final ValueChanged<int> onRange;
  final VoidCallback onLive;

  @override
  State<TwinTimelineBar> createState() => _TwinTimelineBarState();
}

class _TwinTimelineBarState extends State<TwinTimelineBar> {
  /// Sürüklerken gösterilen an (bırakınca yüklenir).
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final t = widget.timeline;
    final live = widget.at == null;
    final total = t == null ? 1.0 : t.to.difference(t.from).inMinutes.toDouble().clamp(1, double.infinity);
    final value = _drag ??
        (t == null || live ? total : widget.at!.difference(t.from).inMinutes.toDouble().clamp(0, total));
    final shown = t?.from.add(Duration(minutes: value.round()));

    return Surface(
      padding: const EdgeInsets.fromLTRB(14, 12, 18, 10),
      child: Row(
        children: [
          Tooltip(
            message: widget.playing ? 'Duraklat' : 'Geçmişi oynat',
            child: InkWell(
              onTap: t == null ? null : widget.onPlayPause,
              borderRadius: BorderRadius.circular(Pt.radiusPill),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t == null ? Pt.surfaceMuted : Pt.accentSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: t == null ? Pt.border : Pt.accent.withValues(alpha: 0.25)),
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: t == null ? Pt.ink3 : Pt.accent,
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 136,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (live && _drag == null) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Pt.successBright,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Pt.successBright.withValues(alpha: 0.5), blurRadius: 6)],
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      live && _drag == null ? 'Canlı' : _label(shown),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        fontFeatures: Pt.tabular,
                        color: live && _drag == null ? Pt.success : Pt.accent,
                      ),
                    ),
                  ],
                ),
                Text(
                  live && _drag == null ? 'Şu anki durum' : 'Geçmiş an gösteriliyor',
                  style: const TextStyle(fontSize: 11.5, color: Pt.ink3),
                ),
              ],
            ),
          ),
          Expanded(
            child: t == null
                ? const Text('Zaman çizelgesi yükleniyor…', style: TextStyle(fontSize: 12, color: Pt.ink3))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Tooltip(
                          message: 'Gri: yeni ihbar · kırmızı: yardım bekleyen bildirimi · çizgi: acil ihbar',
                          child: SizedBox(height: 30, child: CustomPaint(painter: _ActivityPainter(t))),
                        ),
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                          activeTrackColor: live ? Pt.success : Pt.accent,
                          thumbColor: live ? Pt.success : Pt.accent,
                          inactiveTrackColor: Pt.border,
                        ),
                        child: SizedBox(
                          height: 22,
                          child: Slider(
                            value: value.toDouble(),
                            min: 0,
                            max: total.toDouble(),
                            onChanged: (v) => setState(() => _drag = v),
                            onChangeEnd: (v) {
                              setState(() => _drag = null);
                              // sona 2 dk kadar yakınsa canlıya dön
                              widget.onSeek(v >= total - 2 ? null : t.from.add(Duration(minutes: v.round())));
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_label(t.from), style: const TextStyle(fontSize: 11, color: Pt.ink3)),
                            const Text('Şimdi', style: TextStyle(fontSize: 11, color: Pt.ink3)),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 6, label: Text('6 saat')),
              ButtonSegment(value: 24, label: Text('24 saat')),
              ButtonSegment(value: 72, label: Text('3 gün')),
            ],
            selected: {widget.rangeHours},
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            onSelectionChanged: (s) => widget.onRange(s.first),
          ),
          if (!live) ...[
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: widget.onLive,
              icon: const Icon(Icons.sensors, size: 16),
              label: const Text('Canlı\'ya dön'),
            ),
          ],
        ],
      ),
    );
  }
}

String _label(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.day)}.${two(l.month)} ${two(l.hour)}:${two(l.minute)}';
}

/// Dilim başına çubuk: gri = yeni ihbar, kırmızı = yardım bekleyen bildirimi; acil ihbarlar için ince çizgi.
class _ActivityPainter extends CustomPainter {
  _ActivityPainter(this.t);

  final TwinTimeline t;

  @override
  void paint(Canvas canvas, Size size) {
    final n = t.buckets.length;
    if (n == 0) return;
    var max = 1;
    for (final b in t.buckets) {
      if (b.newReports + b.needHelp > max) max = b.newReports + b.needHelp;
    }
    final w = size.width / n;
    final gray = Paint()..color = Pt.ink3.withValues(alpha: 0.45);
    final red = Paint()..color = Pt.danger.withValues(alpha: 0.75);
    for (var i = 0; i < n; i++) {
      final b = t.buckets[i];
      final hr = b.newReports / max * (size.height - 4);
      final hh = b.needHelp / max * (size.height - 4);
      final x = i * w + w * 0.15;
      final bw = w * 0.7;
      if (hr > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - hr, bw, hr), const Radius.circular(3)),
          gray,
        );
      }
      if (hh > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - hr - hh, bw, hh), const Radius.circular(3)),
          red,
        );
      }
    }
    final total = t.to.difference(t.from).inSeconds;
    if (total <= 0) return;
    final tick = Paint()
      ..color = Pt.danger
      ..strokeWidth = 1.5;
    for (final e in t.events) {
      final x = e.at.difference(t.from).inSeconds / total * size.width;
      canvas.drawLine(Offset(x, 0), Offset(x, 5), tick);
    }
  }

  @override
  bool shouldRepaint(covariant _ActivityPainter old) => old.t != t;
}
