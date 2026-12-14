import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/announcements.dart';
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

/// Ana sayfanın en üstündeki belediye/AFAD duyuruları.
/// Kullanıcı "Kapat" diyebilir (bu oturum için). Acil duyurular kapatılamaz.
class AnnouncementsBanner extends StatefulWidget {
  const AnnouncementsBanner({super.key, required this.future});

  final Future<AnnouncementsData> future;

  @override
  State<AnnouncementsBanner> createState() => _AnnouncementsBannerState();
}

class _AnnouncementsBannerState extends State<AnnouncementsBanner> {
  final _dismissed = <String>{};

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AnnouncementsData>(
      future: widget.future,
      builder: (context, snap) {
        final items = (snap.data?.items ?? const <Announcement>[])
            .where((a) => !_dismissed.contains(a.id))
            .toList();
        return AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: items.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Column(
                    children: [
                      for (final a in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _AnnouncementTile(
                            a,
                            isSample: snap.data!.isSample,
                            onDismiss: a.level == AnnouncementLevel.acil
                                ? null
                                : () => setState(() => _dismissed.add(a.id)),
                          ),
                        ),
                    ],
                  ),
                ),
        );
      },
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
                    style: text.labelMedium?.copyWith(color: level.color, letterSpacing: 0.4, fontSize: 12),
                  ),
                  const SizedBox(height: 3),
                  Text(a.title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(a.body, style: text.bodyMedium),
                ],
              ),
            ),
            if (onDismiss != null)
              IconButton(
                tooltip: 'Duyuruyu kapat',
                constraints: const BoxConstraints(minWidth: AppSpacing.minTouch, minHeight: AppSpacing.minTouch),
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, color: level.color.withValues(alpha: 0.8)),
              ),
          ],
        ),
      ),
    );
  }
}
