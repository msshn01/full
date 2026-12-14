import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/announcements.dart';
import '../../utils/tr_format.dart';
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
        if (items.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(
            children: [
              for (final a in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _AnnouncementTile(
                    a,
                    isSample: snap.data!.isSample,
                    onDismiss: a.level == AnnouncementLevel.acil ? null : () => setState(() => _dismissed.add(a.id)),
                  ),
                ),
            ],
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

    return Semantics(
      liveRegion: a.level == AnnouncementLevel.acil,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        decoration: BoxDecoration(
          color: level.background,
          borderRadius: BorderRadius.circular(16),
          border: Border(left: BorderSide(color: level.color, width: 6)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.campaign_rounded, color: level.color, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_levelLabel(a.level)} · ${TrFormat.ago(a.createdAt)}${isSample ? ' · örnek' : ''}',
                    style: text.labelMedium?.copyWith(color: level.color, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(a.title, style: text.titleSmall),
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
                icon: const Icon(Icons.close_rounded),
              ),
          ],
        ),
      ),
    );
  }
}
