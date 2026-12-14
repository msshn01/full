import 'package:flutter/material.dart';

import '../app/theme.dart';

// Diğer ekip üyelerinin sekmeleri için geçici sayfalar.
// Gerçek ekranlar hazır olunca app/shell.dart içindeki _pages listesinde değiştirilecek.

/// Asistan — Temel
class AssistantPlaceholder extends StatelessWidget {
  const AssistantPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const _ComingSoon(
        icon: Icons.chat_bubble_rounded,
        title: 'Şehir Asistanı',
        description: 'Erzincan hakkında soru sorun: hava, yollar, kesintiler, eczaneler…',
      );
}

/// Bildir — İzzet
class ReportPlaceholder extends StatelessWidget {
  const ReportPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const _ComingSoon(
        icon: Icons.campaign_rounded,
        title: 'Sorun Bildir',
        description: 'Çukur, arıza, yanmayan lamba ya da yardım talebi. Fotoğraf çekin, konumu ekleyin.',
      );
}

/// Acil — Musa
class EmergencyPlaceholder extends StatelessWidget {
  const EmergencyPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const _ComingSoon(
        icon: Icons.sos_rounded,
        title: 'Acil Durum',
        description: 'Deprem ve acil durumlarda: en yakın toplanma alanı, "Güvendeyim" bildirimi, acil numaralar.',
        color: AppColors.crisis,
      );
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.icon, required this.title, required this.description, this.color});

  final IconData icon;
  final String title;
  final String description;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: c),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: text.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            Text(description, style: text.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.lg),
            Text('Bu bölüm hazırlanıyor.', style: text.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
