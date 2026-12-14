import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/city_mode_service.dart';

/// Acil durum / kriz modu (sahibi: Musa).
/// Güvendeyim / Yardım lazım, en yakın toplanma alanı, acil ihtiyaç bildirimi, deprem rehberi.
class EmergencyPage extends StatelessWidget {
  const EmergencyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isCrisis = context.watch<CityModeService>().isCrisis;
    return Center(
      child: Text(isCrisis ? 'KRİZ MODU AKTİF — Musa' : 'Acil durum (hazırlık) — Musa'),
    );
  }
}
