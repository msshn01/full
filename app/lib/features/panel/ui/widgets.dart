import 'package:flutter/material.dart';

import '../../../core/models/categories.dart';
import 'tokens.dart';

/// Beyaz, ince çerçeveli yüzey. Panelin bütün kartları bundan türer.
class Surface extends StatelessWidget {
  const Surface({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color ?? Pt.surface,
        borderRadius: BorderRadius.circular(Pt.radius),
        border: Border.all(color: Pt.border),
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
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 18),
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
      crossAxisAlignment: CrossAxisAlignment.start,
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
        if (trailing != null) trailing!,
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

/// Üst sıradaki sayı kutucukları.
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.label, required this.value, this.hint, this.tone, this.icon});

  final String label;
  final String value;
  final String? hint;
  final Color? tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Surface(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: tone ?? Pt.ink3),
                const SizedBox(width: 6),
              ],
              Expanded(child: Text(label, style: t.bodySmall?.copyWith(color: Pt.ink2, fontWeight: FontWeight.w500))),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.8,
              height: 1,
              color: tone ?? Pt.ink,
              fontFeatures: Pt.tabular,
            ),
          ),
          const SizedBox(height: 8),
          Text(hint ?? ' ', style: t.bodySmall?.copyWith(color: Pt.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Küçük etiket. `dot` verilirse solunda renkli nokta olur.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.color, this.background, this.dot = false, this.icon});

  final String label;
  final Color color;
  final Color? background;
  final bool dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600, height: 1.3)),
        ],
      ),
    );
  }
}

/// Aciliyet: 5 parçalı küçük gösterge + sayı.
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
        children: [
          for (var i = 1; i <= 5; i++)
            Container(
              width: 5,
              height: 6.0 + i * 2,
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                color: i <= urgency ? c : Pt.border,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          if (showNumber) ...[
            const SizedBox(width: 6),
            Text('$urgency',
                style: TextStyle(fontWeight: FontWeight.w600, color: c, fontSize: 13, fontFeatures: Pt.tabular)),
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
            Icon(icon, size: 28, color: Pt.ink3),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Pt.ink2)),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      ),
    );
  }
}

/// Yatay çubuk listesi (kategori, ihtiyaç, mahalle dağılımı).
class BarList extends StatelessWidget {
  const BarList({super.key, required this.items, this.color = Pt.accent, this.maxItems = 6});

  final List<(String, int)> items;
  final Color color;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const EmptyState(icon: Icons.bar_chart, text: 'Veri yok');
    final shown = items.take(maxItems).toList();
    final max = shown.map((e) => e.$2).fold<int>(1, (a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final (label, value) in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 128,
                  child: Text(label,
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Pt.ink2)),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Stack(
                      children: [
                        Container(
                            height: 8,
                            decoration: BoxDecoration(color: Pt.surfaceMuted, borderRadius: BorderRadius.circular(4))),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOut,
                          height: 8,
                          width: c.maxWidth * (value / max),
                          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text('$value',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, fontFeatures: Pt.tabular)),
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
