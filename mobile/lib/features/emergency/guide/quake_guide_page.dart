import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../utils/launch.dart';

/// Deprem anı rehberi. Tamamen uygulamanın içinde: internet olmadan açılır.
/// İçerik AFAD'ın kamuya açık "Deprem anında / sonrasında" önerilerinden özetlenmiştir.
class QuakeGuidePage extends StatelessWidget {
  const QuakeGuidePage({super.key});

  static const sections = <GuideSection>[
    GuideSection(
      icon: Icons.shield_rounded,
      color: AppColors.crisis,
      title: 'Deprem anında: ÇÖK – KAPAN – TUTUN',
      steps: [
        'Sağlam bir masa ya da koltuğun yanına ÇÖK.',
        'Başını ve enseni kollarınla KAPAN.',
        'Masanın ayağına TUTUN, sarsıntı bitene kadar yerinden ayrılma.',
        'Pencerelerden, camlardan, devrilebilecek dolaplardan uzak dur.',
        'Merdivene, balkona ve asansöre koşma. Dışarı çıkmaya çalışma.',
        'Dışarıdaysan binalardan, ağaçlardan ve elektrik direklerinden uzaklaş.',
        'Araçtaysan köprü ve üst geçitten uzakta, yol kenarında dur; araçta kal.',
      ],
    ),
    GuideSection(
      icon: Icons.domain_disabled_rounded,
      color: AppColors.danger,
      title: 'Enkaz altındaysan',
      steps: [
        'Sakin kal, gücünü koru. Gereksiz yere bağırma.',
        'Ağzını ve burnunu bir kumaşla kapat, toz soluma.',
        'Borulara ya da duvara vurarak ses çıkar. Düdüğün varsa çal.',
        'Kibrit, çakmak yakma: gaz kaçağı olabilir.',
        'Telefonunu kısa aralıklarla kullan, şarjını koru.',
        'Uygulamada YARDIM İSTE\'ye bas: internet olmasa da LoRa kartı yakınındaki kurtarıcılara iletir.',
      ],
    ),
    GuideSection(
      icon: Icons.directions_walk_rounded,
      color: AppColors.success,
      title: 'Sarsıntı bitince',
      steps: [
        'Önce kendini, sonra yanındakileri yaralanma için kontrol et.',
        'Gaz, elektrik ve suyu kapat. Gaz kokusu varsa ışık açma.',
        'Ayakkabı giy, acil çantanı al, merdivenle sakince çık.',
        'Hasarlı binalara geri girme: artçı sarsıntılar olabilir.',
        'En yakın toplanma alanına yürü. Yakınlarına "Güvendeyim" bildir.',
        'Telefonla sadece gerçekten gerektiğinde ara; hatları kurtarma ekiplerine bırak.',
      ],
    ),
    GuideSection(
      icon: Icons.backpack_rounded,
      color: AppColors.copper,
      title: 'Acil durum çantası',
      steps: [
        'Su (kişi başı en az 3 günlük) ve bozulmayan yiyecek.',
        'Düdük, el feneri, yedek pil, powerbank.',
        'İlk yardım malzemesi ve düzenli kullandığın ilaçlar.',
        'Kimlik ve önemli belgelerin fotokopileri, bir miktar nakit.',
        'Battaniye, yedek kıyafet, hijyen malzemesi.',
      ],
    ),
  ];

  static const numbers = <(String, String, String)>[
    ('112', 'Acil Çağrı', 'Ambulans, itfaiye, polis, AFAD: tek numara'),
    ('187', 'Doğalgaz arıza', 'Gaz kaçağı'),
    ('186', 'Elektrik arıza', 'Kopan kablo, direk'),
    ('185', 'Su arıza', 'Patlayan boru'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Deprem anı rehberi')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (final s in sections) _SectionCard(section: s),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Acil numaralar',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (number, title, hint) in numbers)
            Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.dangerBg,
                  child: Text(
                    number,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
                title: Text(title),
                subtitle: Text(hint),
                trailing: const Icon(
                  Icons.call_rounded,
                  color: AppColors.danger,
                ),
                onTap: () => callNumber(context, number),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Kaynak: AFAD deprem anında ve sonrasında yapılması gerekenler önerilerinden özetlenmiştir. '
            'Bu sayfa internet olmadan da açılır.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class GuideSection {
  const GuideSection({
    required this.icon,
    required this.color,
    required this.title,
    required this.steps,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<String> steps;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final GuideSection section;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(section.icon, color: section.color, size: 28),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    section.title,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: section.color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final (i, step) in section.steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      child: Text(
                        '${i + 1}.',
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Expanded(child: Text(step, style: text.bodyMedium)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
