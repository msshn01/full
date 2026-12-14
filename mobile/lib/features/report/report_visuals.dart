import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'report_models.dart';

/// Kategorilerin ikonu ve rengi (Bildir ekranı ve Bildirimlerim listesi).
extension ReportCategoryVisual on ReportCategory {
  IconData get icon => switch (code) {
    'ALTYAPI_YOL' => Icons.add_road_rounded,
    'AYDINLATMA' => Icons.lightbulb_rounded,
    'SU_KANALIZASYON' => Icons.water_drop_rounded,
    'COP_CEVRE' => Icons.delete_rounded,
    'TRAFIK' => Icons.traffic_rounded,
    'PARK_BAHCE' => Icons.park_rounded,
    'GURULTU' => Icons.volume_up_rounded,
    'GUVENLIK' => Icons.shield_rounded,
    'CEVRE_DUZENI' => Icons.storefront_rounded,
    'KAR_BUZLANMA' => Icons.ac_unit_rounded,
    'SOSYAL_YARDIM' => Icons.volunteer_activism_rounded,
    'ENKAZ' => Icons.domain_disabled_rounded,
    'YARALI' => Icons.personal_injury_rounded,
    'SU_GIDA' => Icons.local_drink_rounded,
    'BARINMA' => Icons.cottage_rounded,
    'ILAC_SAGLIK' => Icons.medication_rounded,
    'YANGIN' => Icons.local_fire_department_rounded,
    'GAZ_KACAGI' => Icons.gas_meter_rounded,
    _ => Icons.more_horiz_rounded,
  };

  Color get color => switch (code) {
    'ALTYAPI_YOL' => const Color(0xFF6D4C41),
    'AYDINLATMA' => const Color(0xFFB7791F),
    'SU_KANALIZASYON' => const Color(0xFF1565C0),
    'COP_CEVRE' => const Color(0xFF2E7D32),
    'TRAFIK' => const Color(0xFFD84315),
    'PARK_BAHCE' => const Color(0xFF388E3C),
    'GURULTU' => const Color(0xFF6A1B9A),
    'GUVENLIK' => const Color(0xFF283593),
    'CEVRE_DUZENI' => const Color(0xFF00838F),
    'KAR_BUZLANMA' => const Color(0xFF0277BD),
    'SOSYAL_YARDIM' => const Color(0xFFC2185B),
    'DIGER' => const Color(0xFF546E7A),
    _ => AppColors.crisis,
  };
}

extension ReportStatusVisual on ReportStatus {
  Color get color => switch (this) {
    ReportStatus.received => AppColors.info,
    ReportStatus.inProgress => AppColors.warning,
    ReportStatus.resolved => AppColors.success,
  };

  IconData get icon => switch (this) {
    ReportStatus.received => Icons.inbox_rounded,
    ReportStatus.inProgress => Icons.engineering_rounded,
    ReportStatus.resolved => Icons.check_circle_rounded,
  };
}

/// Renkli yuvarlak köşeli kategori ikonu.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key, this.size = 44});

  final ReportCategory? category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = category;
    final color = c?.color ?? AppColors.brand;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        c?.icon ?? Icons.campaign_rounded,
        color: color,
        size: size * 0.56,
      ),
    );
  }
}
