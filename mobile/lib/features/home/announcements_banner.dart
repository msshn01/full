import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../data/announcements.dart';
import '../../data/weather.dart';
import '../../utils/tr_format.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';

StatusLevel _levelOf(AnnouncementLevel l) => switch (l) {
  AnnouncementLevel.acil => StatusLevel.danger,
  AnnouncementLevel.uyari => StatusLevel.warning,
  AnnouncementLevel.info => StatusLevel.info,
};

String _levelLabel(AnnouncementLevel l) => switch (l) {
  AnnouncementLevel.acil => 'ACİL DUYURU',
  AnnouncementLevel.uyari => 'UYARI',
  AnnouncementLevel.info => 'DUYURU',
};

/// Ana sayfanın en üstündeki TEK uyarı alanı.
///
/// Belediye/AFAD duyuruları ve hava (buzlanma, kar…) uyarıları arasından
/// yalnızca en önemli BİR tanesi gösterilir; uyarılar üst üste yığılmaz.
/// Öncelik: acil duyuru > tehlikeli hava > uyarı duyurusu > hava uyarısı > bilgi duyurusu.
///
/// Her uyarı bir kez çıkar: gösterildiği oturumdan sonra bir daha gelmez,
/// kapatılınca hemen kaybolur. Acil duyurular kapatılamaz ve her açılışta görünür.
/// (Bütün hava uyarıları "Hava" sekmesinde her zaman listelenir.)
class HomeAlert extends StatelessWidget {
  const HomeAlert({
    super.key,
    required this.announcements,
    required this.weather,
  });

  final Future<AnnouncementsData> announcements;
  final Future<WeatherData> weather;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return FutureBuilder<AnnouncementsData>(
      future: announcements,
      builder: (context, aSnap) => FutureBuilder<WeatherData>(
        future: weather,
        builder: (context, wSnap) {
          final candidates = <_Candidate>[];
          final data = aSnap.data;
          for (final a in data?.items ?? const <Announcement>[]) {
            final urgent = a.level == AnnouncementLevel.acil;
            final key = 'duyuru:${a.id}';
            if (!state.canShowAlert(key, urgent: urgent)) continue;
            final rank = switch (a.level) {
              AnnouncementLevel.acil => 0,
              AnnouncementLevel.uyari => 2,
              AnnouncementLevel.info => 4,
            };
            candidates.add(
              _Candidate(
                rank,
                key,
                _AnnouncementTile(
                  a,
                  isSample: data!.isSample,
                  onDismiss: urgent
                      ? null
                      : () => AppScope.read(context).dismissAlert(key),
                ),
              ),
            );
          }
          final w = wSnap.data;
          if (w != null) {
            // Gün anahtarı: yarın yeni bir buzlanma uyarısı yine bir kez çıkar.
            final now = DateTime.now();
            final day = '${now.year}-${now.month}-${now.day}';
            for (final warning in iceWarnings(w)) {
              final key = 'hava:${warning.title}:$day';
              if (!state.canShowAlert(key)) continue;
              final rank = warning.level == WarningLevel.danger ? 1 : 3;
              candidates.add(
                _Candidate(
                  rank,
                  key,
                  _WeatherAlertTile(
                    warning,
                    onDismiss: () => AppScope.read(context).dismissAlert(key),
                  ),
                ),
              );
            }
          }
          candidates.sort((a, b) => a.rank.compareTo(b.rank));
          final top = candidates.isEmpty ? null : candidates.first;
          if (top != null) {
            // Gösterildi olarak işaretle: sonraki açılışta bir daha çıkmaz.
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => state.markAlertShown(top.key),
            );
          }
          return AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: top == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      key: ValueKey(top.key),
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: top.tile,
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _Candidate {
  _Candidate(this.rank, this.key, this.tile);

  final int rank;
  final String key;
  final Widget tile;
}

/// Hava uyarısı, duyuru kartıyla aynı görünümde (kapatılabilir).
class _WeatherAlertTile extends StatelessWidget {
  const _WeatherAlertTile(this.w, {required this.onDismiss});

  final WeatherWarning w;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final level = switch (w.level) {
      WarningLevel.danger => StatusLevel.danger,
      WarningLevel.warning => StatusLevel.warning,
      WarningLevel.info => StatusLevel.info,
    };
    return Stack(
      children: [
        AlertBox(level: level, title: w.title, message: w.message),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: 'Uyarıyı kapat',
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouch,
              minHeight: AppSpacing.minTouch,
            ),
            onPressed: onDismiss,
            icon: Icon(
              Icons.close_rounded,
              color: level.color.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    );
  }
}

class _AnnouncementTile extends StatelessWidget {
  const _AnnouncementTile(this.a, {required this.isSample, this.onDismiss});

  final Announcement a;
  final bool isSample;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final level = _levelOf(a.level);
    final isUrgent = a.level == AnnouncementLevel.acil;

    return Semantics(
      liveRegion: isUrgent,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: BoxDecoration(
          color: level.background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: level.color.withValues(alpha: 0.28)),
          boxShadow: [
            BoxShadow(
              color: level.color.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: level.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: isUrgent
                  ? Center(child: PulseDot(color: level.color, size: 10))
                  : Icon(Icons.campaign_rounded, color: level.color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_levelLabel(a.level)} · ${TrFormat.ago(a.createdAt)}${isSample ? ' · örnek' : ''}',
                    style: text.labelMedium?.copyWith(
                      color: level.color,
                      letterSpacing: 0.4,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    a.title,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(a.body, style: text.bodyMedium),
                  // Panelden fotoğraflı yayınlanan duyurular (fotoğraf yüklenemezse gizlenir)
                  if (a.imageUrl != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(
                          a.imageUrl!,
                          fit: BoxFit.cover,
                          cacheWidth:
                              (MediaQuery.sizeOf(context).width *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          semanticLabel: 'Duyuru fotoğrafı',
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onDismiss != null)
              IconButton(
                tooltip: 'Duyuruyu kapat',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouch,
                  minHeight: AppSpacing.minTouch,
                ),
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  color: level.color.withValues(alpha: 0.8),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
