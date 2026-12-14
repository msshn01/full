import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/motion.dart';

// Diğer ekip üyelerinin sekmeleri için Erzincan tasarımıyla uyumlu geçici sayfalar.
// Gerçek ekranlar hazır olunca app/shell.dart içindeki _pages listesinde değiştirilecek.

/// Asistan — Temel
class AssistantPlaceholder extends StatelessWidget {
  const AssistantPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const _TabPreview(
    icon: Icons.auto_awesome_rounded,
    title: 'Erzincan Şehir Asistanı',
    subtitle: 'Yapay zekâ destekli canlı şehir rehberi',
    description: 'Hava, geçit yolları, kesintiler, nöbetçi eczaneler ve acil durumlar hakkında doğal dilde soru sorun.',
    accent: AppColors.alpineTeal,
    highlights: [
      '“Bugün Sakaltutan Geçidi açık mı?”',
      '“Mahallemde su veya elektrik kesintisi var mı?”',
      '“En yakın nöbetçi eczane nerede?”',
    ],
  );
}

/// Bildir — İzzet
class ReportPlaceholder extends StatelessWidget {
  const ReportPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const _TabPreview(
    icon: Icons.campaign_rounded,
    title: 'Sorun ve Yardım Bildir',
    subtitle: 'Fotoğraf + konum ile belediyeye anında ulaştırın',
    description: 'Yol çukuru, arıza, sokak aydınlatması veya sosyal yardım taleplerini saniyeler içinde iletin.',
    accent: AppColors.copper,
    highlights: [
      'Yapay zekâ ile otomatik kategori ve aciliyet analizi',
      'Haritadan tek dokunuşla konum seçimi',
      'Bildirimlerinizin anlık durum takibi',
    ],
  );
}

/// Acil — Musa
class EmergencyPlaceholder extends StatelessWidget {
  const EmergencyPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const _TabPreview(
    icon: Icons.sos_rounded,
    title: 'Acil Durum ve Kriz Merkezi',
    subtitle: 'Deprem ve afet anında hayat kurtaran mod',
    description: 'Kriz anında en yakın toplanma alanı, tek dokunuşla "Güvendeyim" bildirimi ve acil yardım hattı.',
    accent: AppColors.crisis,
    highlights: [
      'En yakın AFAD toplanma alanına yol tarifi',
      'Tek dokunuşla “Güvendeyim” / “Yardım Lazım”',
      '112, AFAD ve İtfaiye hızlı erişim + çevrimdışı rehber',
    ],
  );
}

class _TabPreview extends StatelessWidget {
  const _TabPreview({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.accent,
    required this.highlights,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String description;
  final Color accent;
  final List<String> highlights;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: FadeSlideIn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [accent, accent.withValues(alpha: 0.82)],
                ),
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.24),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(icon, size: 34, color: Colors.white),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: text.headlineSmall?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: text.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(description, style: text.bodyLarge),
                  const SizedBox(height: AppSpacing.md),
                  for (final item in highlights)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: accent,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(item, style: text.bodyMedium)),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.construction_rounded,
                          size: 18,
                          color: accent,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Bu bölüm ekip entegrasyonu için hazırlanıyor.',
                            style: text.bodySmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
