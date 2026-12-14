import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'motion.dart';

/// Durum seviyesi. Her seviyenin rengi + simgesi + yazısı birlikte gösterilir.
enum StatusLevel { ok, info, warning, danger }

extension StatusLevelStyle on StatusLevel {
  Color get color => switch (this) {
        StatusLevel.ok => AppColors.success,
        StatusLevel.info => AppColors.info,
        StatusLevel.warning => AppColors.warning,
        StatusLevel.danger => AppColors.danger,
      };

  Color get background => switch (this) {
        StatusLevel.ok => AppColors.successBg,
        StatusLevel.info => AppColors.infoBg,
        StatusLevel.warning => AppColors.warningBg,
        StatusLevel.danger => AppColors.dangerBg,
      };

  IconData get icon => switch (this) {
        StatusLevel.ok => Icons.check_circle_rounded,
        StatusLevel.info => Icons.info_rounded,
        StatusLevel.warning => Icons.warning_amber_rounded,
        StatusLevel.danger => Icons.error_rounded,
      };
}

/// Ana sayfa bölüm ayırıcısı: bilgileri önem ve kategoriye göre gruplar.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.accent,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final c = accent ?? scheme.primary;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.sm, left: 2, right: 2),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          if (icon != null) ...[
            Icon(icon, size: 19, color: c),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ana sayfadaki her bilginin kartı: yumuşak gölge, belirgin kategori rozeti + içerik.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.accent,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? accent;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final color = accent ?? scheme.primary;

    return Semantics(
      container: true,
      label: title,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardSurface,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          border: Border.all(
            color: highlighted ? color.withValues(alpha: 0.45) : scheme.outlineVariant,
            width: highlighted ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A2540).withValues(alpha: highlighted ? 0.08 : 0.045),
              blurRadius: highlighted ? 20 : 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                color.withValues(alpha: 0.16),
                                color.withValues(alpha: 0.07),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: color.withValues(alpha: 0.18)),
                          ),
                          child: Icon(icon, color: color, size: 25),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                              if (subtitle != null)
                                Text(
                                  subtitle!,
                                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                            ],
                          ),
                        ),
                        ?trailing,
                        if (onTap != null && trailing == null)
                          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
                      ],
                    ),
                    const SizedBox(height: 14),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Renk + simge + yazı ile durum etiketi (ör. "Açık", "Buzlanma riski").
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.level, required this.label, this.live = false});

  final StatusLevel level;
  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: level.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: level.color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: PulseDot(color: level.color, size: 7),
            )
          else ...[
            Icon(level.icon, size: 16, color: level.color),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: level.color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dikkat çekmesi gereken uyarı kutusu (buzlanma, kesinti, duyuru...).
class AlertBox extends StatelessWidget {
  const AlertBox({super.key, required this.level, required this.title, this.message});

  final StatusLevel level;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: level == StatusLevel.danger,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: level.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: level.color.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: level.color.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: level.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(level.icon, color: level.color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall?.copyWith(color: level.color, fontWeight: FontWeight.w800)),
                  if (message != null) ...[
                    const SizedBox(height: 3),
                    Text(message!, style: text.bodyMedium),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kart içi yükleniyor göstergesi: yumuşak parıltılı iskelet (shimmer).
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.label = 'Yükleniyor…'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerBar(height: 20, width: 180),
            const SizedBox(height: 10),
            const ShimmerBar(height: 14),
            const SizedBox(height: 8),
            const ShimmerBar(height: 14, width: 230),
            const SizedBox(height: 10),
            Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// Kart içi hata + tekrar dene. Demo hiçbir zaman boş/kırmızı ekranla kalmasın.
class ErrorBlock extends StatelessWidget {
  const ErrorBlock({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AlertBox(level: StatusLevel.warning, title: message),
        if (onRetry != null) ...[
          const SizedBox(height: AppSpacing.xs),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tekrar dene'),
          ),
        ],
      ],
    );
  }
}

/// Kartın altındaki küçük satır: "Kaynak: Open-Meteo · 11:42" / "Örnek veri".
class SourceLine extends StatelessWidget {
  const SourceLine({super.key, required this.source, this.updatedAt, this.isSample = false});

  final String source;
  final DateTime? updatedAt;
  final bool isSample;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 12.5);
    final time = updatedAt == null
        ? ''
        : ' · ${updatedAt!.hour.toString().padLeft(2, '0')}:${updatedAt!.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(
            isSample ? Icons.science_outlined : Icons.verified_outlined,
            size: 15,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              isSample ? 'Örnek veri · $source' : 'Kaynak: $source$time',
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
