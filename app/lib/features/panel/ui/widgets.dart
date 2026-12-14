import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/models/categories.dart';
import 'tokens.dart';

/// iOS 26 Liquid Glass: gerçek arka plan bulanıklığı, üstten gelen yumuşak parlama ve ince cam kenarlığı.
/// Harita üstündeki kontroller, açıklamalar, yan menü ve yüzen çubuklar için kullanılır.
class GlassBox extends StatelessWidget {
  const GlassBox({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = Pt.radius,
    this.blur = 20,
    this.dark = false,
    this.shadows = Pt.glassShadow,
    this.tint,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final bool dark;
  final List<BoxShadow>? shadows;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final topColor = tint ?? (dark ? const Color(0xCC1C212B) : const Color(0xEBFFFFFF));
    final bottomColor = tint != null
        ? tint!.withValues(alpha: (tint!.a * 0.85).clamp(0.0, 1.0))
        : (dark ? const Color(0xB3151922) : const Color(0xCCFFFFFF));
    final borderColor = dark ? Colors.white.withValues(alpha: 0.16) : Pt.glassHighlight;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadows,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [topColor, bottomColor],
              ),
              border: Border.all(color: borderColor, width: 1.1),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Yüzen, ince parlak çerçeveli Apple cam kartı. Panelin bütün kartları bundan türer.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.radius = Pt.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        gradient: color == null
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFAFFFFFF), Color(0xEBFFFFFF)],
              )
            : null,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Pt.border, width: 1),
        boxShadow: Pt.cardShadow,
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Başlıklı kart: başlık satırı + içerik.
class PanelCard extends StatelessWidget {
  const PanelCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 20),
    this.expandChild = false,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool expandChild;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: t.titleMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: t.bodySmall?.copyWith(color: Pt.ink3)),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
    return Surface(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: expandChild ? MainAxisSize.max : MainAxisSize.min,
        children: [
          header,
          const SizedBox(height: 14),
          if (expandChild) Expanded(child: child) else child,
        ],
      ),
    );
  }
}

/// Üst sıradaki Apple tarzı KPI kutucukları (renkli simge rozeti + yumuşak hover yükseltmesi).
class KpiTile extends StatefulWidget {
  const KpiTile({super.key, required this.label, required this.value, this.hint, this.tone, this.icon});

  final String label;
  final String value;
  final String? hint;
  final Color? tone;
  final IconData? icon;

  @override
  State<KpiTile> createState() => _KpiTileState();
}

class _KpiTileState extends State<KpiTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final accent = widget.tone ?? Pt.accent;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFCFFFFFF), Color(0xE8FFFFFF)],
          ),
          borderRadius: BorderRadius.circular(Pt.radius),
          border: Border.all(
            color: _hover ? accent.withValues(alpha: 0.28) : Pt.border,
            width: 1,
          ),
          boxShadow: _hover
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                    spreadRadius: -4,
                  ),
                  const BoxShadow(color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
                ]
              : Pt.cardShadow,
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(color: Pt.ink2, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ),
                if (widget.icon != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: (widget.tone ?? Pt.accent).withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(widget.icon, size: 17, color: widget.tone ?? Pt.accent),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              widget.value,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.0,
                height: 1.05,
                color: widget.tone ?? Pt.ink,
                fontFeatures: Pt.tabular,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.hint ?? ' ',
              style: t.bodySmall?.copyWith(color: Pt.ink3, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Cam dokulu küçük kapsül etiket. `dot` verilirse solunda yumuşak parlayan nokta olur.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.color, this.background, this.dot = false, this.icon});

  final String label;
  final Color color;
  final Color? background;
  final bool dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bg = background ?? color.withValues(alpha: 0.11);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Pt.radiusPill),
        border: Border.all(
          color: background != null ? Colors.white.withValues(alpha: 0.18) : color.withValues(alpha: 0.20),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 5, spreadRadius: 1)],
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600, height: 1.25, letterSpacing: -0.1),
          ),
        ],
      ),
    );
  }
}

/// Aciliyet: 5 parçalı yuvarlatılmış gösterge + sayı.
class UrgencyMeter extends StatelessWidget {
  const UrgencyMeter(this.urgency, {super.key, this.showNumber = true});

  final int urgency;
  final bool showNumber;

  @override
  Widget build(BuildContext context) {
    final c = Pt.urgency(urgency);
    return Tooltip(
      message: 'Aciliyet $urgency / 5',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 1; i <= 5; i++)
            Container(
              width: 5,
              height: 6.0 + i * 2.2,
              margin: const EdgeInsets.only(right: 2.5),
              decoration: BoxDecoration(
                color: i <= urgency ? c : const Color(0x180F172A),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          if (showNumber) ...[
            const SizedBox(width: 6),
            Text(
              '$urgency',
              style: TextStyle(fontWeight: FontWeight.w700, color: c, fontSize: 13, fontFeatures: Pt.tabular),
            ),
          ],
        ],
      ),
    );
  }
}

/// İhbar durumu etiketi.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final String status;

  static (Color, String) style(String status) => switch (status) {
        ReportStatuses.inProgress => (Pt.warning, 'İşlemde'),
        ReportStatuses.resolved => (Pt.success, 'Çözüldü'),
        _ => (Pt.accent, 'Alındı'),
      };

  @override
  Widget build(BuildContext context) {
    final (color, label) = style(status);
    return Pill(label: label, color: color, dot: true);
  }
}

/// Boş / hata durumu.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Pt.surfaceMuted,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Pt.border),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 24, color: Pt.ink3),
            ),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Pt.ink2, height: 1.45)),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

/// Yatay çubuk listesi (kategori, ihtiyaç, mahalle dağılımı) — yuvarlatılmış gradyan barlar.
class BarList extends StatelessWidget {
  const BarList({super.key, required this.items, this.color = Pt.accent, this.maxItems = 6});

  final List<(String, int)> items;
  final Color color;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const EmptyState(icon: Icons.bar_chart_rounded, text: 'Veri yok');
    final shown = items.take(maxItems).toList();
    final max = shown.map((e) => e.$2).fold<int>(1, (a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final (label, value) in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 128,
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Pt.ink2, fontWeight: FontWeight.w500),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Stack(
                      children: [
                        Container(
                          height: 9,
                          decoration: BoxDecoration(
                            color: Pt.surfaceMuted,
                            borderRadius: BorderRadius.circular(Pt.radiusPill),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          height: 9,
                          width: (c.maxWidth * (value / max)).clamp(0.0, c.maxWidth),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color.withValues(alpha: 0.78), color],
                            ),
                            borderRadius: BorderRadius.circular(Pt.radiusPill),
                            boxShadow: [
                              BoxShadow(
                                color: color.withValues(alpha: 0.25),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 38,
                  child: Text(
                    '$value',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, fontFeatures: Pt.tabular),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Sayfa başlığı (her sayfanın en üstü).
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.headlineSmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: t.bodyMedium?.copyWith(color: Pt.ink2)),
                ],
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ],
      ),
    );
  }
}

/// "5 dk önce" biçimi.
String timeAgo(DateTime? d, {DateTime? now}) {
  if (d == null) return '—';
  final diff = (now ?? DateTime.now()).difference(d.toLocal());
  if (diff.inSeconds < 60) return 'az önce';
  if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
  if (diff.inHours < 24) return '${diff.inHours} sa önce';
  if (diff.inDays < 7) return '${diff.inDays} gün önce';
  return formatDate(d);
}

String two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${two(l.day)}.${two(l.month)}.${l.year} ${two(l.hour)}:${two(l.minute)}';
}

String formatTime(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
}

const reportTypeLabels = {'IHBAR': 'İhbar', 'ARIZA': 'Arıza', 'YARDIM': 'Yardım', 'ACIL': 'Acil'};
