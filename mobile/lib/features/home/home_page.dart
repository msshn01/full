import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

/// Ana sayfa (Emircan): günlük şehir bilgileri kartları.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
      children: [
        Text(TrFormat.greeting(now), style: text.headlineSmall),
        Text(TrFormat.longDate(now), style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.md),
        // Tasarım sistemi önizlemesi — gerçek kartlar sonraki adımlarda gelecek.
        const InfoCard(
          icon: Icons.dashboard_customize_rounded,
          title: 'Günlük bilgiler',
          subtitle: 'Hava, yol, kesinti, eczane',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  StatusChip(level: StatusLevel.ok, label: 'Açık'),
                  StatusChip(level: StatusLevel.warning, label: 'Dikkat'),
                  StatusChip(level: StatusLevel.danger, label: 'Kapalı'),
                ],
              ),
              SizedBox(height: AppSpacing.md),
              AlertBox(level: StatusLevel.info, title: 'Kartlar hazırlanıyor', message: 'Hava durumu ve depremler bir sonraki adımda.'),
              SourceLine(source: 'Tasarım önizlemesi', isSample: true),
            ],
          ),
        ),
      ],
    );
  }
}
