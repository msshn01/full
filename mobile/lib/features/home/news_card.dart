import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/news.dart';
import '../../utils/launch.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

/// Erzincan haberleri kartı. Habere dokununca tarayıcıda açılır.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.future, required this.onRetry});

  final Future<NewsData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.newspaper_rounded,
      title: 'Haberler',
      subtitle: 'Erzincan\'dan son gelişmeler',
      accent: AppColors.info,
      child: FutureBuilder<NewsData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Haberler alınıyor…');
          }
          final d = snap.data;
          if (snap.hasError || d == null) {
            return ErrorBlock(message: 'Haberler şu an alınamadı.', onRetry: onRetry);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < d.items.length; i++)
                _NewsRow(d.items[i], isLast: i == d.items.length - 1),
              SourceLine(source: 'Google Haberler', updatedAt: d.updatedAt, isSample: d.isSample),
            ],
          );
        },
      ),
    );
  }
}

class _NewsRow extends StatelessWidget {
  const _NewsRow(this.n, {required this.isLast});

  final NewsItem n;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final canOpen = n.link.isNotEmpty;
    final meta = [if (n.source.isNotEmpty) n.source, TrFormat.ago(n.published)].join(' · ');

    return Semantics(
      label: '${n.title}. $meta.${canOpen ? ' Açmak için dokunun.' : ''}',
      button: canOpen,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: canOpen ? () => openWeb(context, n.link) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: isLast ? null : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.title, style: text.titleSmall, maxLines: 3, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text(meta, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              if (canOpen) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
