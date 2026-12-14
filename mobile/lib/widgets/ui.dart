import 'package:flutter/material.dart';

import '../app/theme.dart';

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

/// Ana sayfadaki her bilginin kartı: simge + başlık + içerik.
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
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final color = accent ?? scheme.primary;

    return Semantics(
      container: true,
      label: title,
      child: Card(
        clipBehavior: Clip.antiAlias,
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
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: color, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: text.titleMedium),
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
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Renk + simge + yazı ile durum etiketi (ör. "Açık", "Buzlanma riski").
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.level, required this.label});

  final StatusLevel level;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: level.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: level.color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(level.icon, size: 18, color: level.color),
          const SizedBox(width: 6),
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
          border: Border(left: BorderSide(color: level.color, width: 6)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(level.icon, color: level.color, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall?.copyWith(color: level.color)),
                  if (message != null) ...[
                    const SizedBox(height: 2),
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

/// Kart içi yükleniyor göstergesi.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.label = 'Yükleniyor…'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
        ],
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
        if (onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Tekrar dene'),
          ),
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
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final time = updatedAt == null
        ? ''
        : ' · ${updatedAt!.hour.toString().padLeft(2, '0')}:${updatedAt!.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Icon(isSample ? Icons.science_outlined : Icons.cloud_done_outlined, size: 16, color: scheme.onSurfaceVariant),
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
