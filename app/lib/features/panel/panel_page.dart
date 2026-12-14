import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/city_mode_service.dart';
import '../../core/models/city_state.dart';

/// Belediye / AFAD web paneli (sahibi: Temel).
/// İhbar haritası + kuyruk, kriz modu aç/kapat, kriz görünümü, duyurular.
class PanelPage extends StatelessWidget {
  const PanelPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cityMode = context.watch<CityModeService>();
    return Scaffold(
      appBar: AppBar(title: const Text('ŞehirAsistan — Belediye / AFAD Paneli')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Şehir modu: ${cityMode.isCrisis ? "KRİZ" : "NORMAL"}',
                style: Theme.of(context).textTheme.headlineSmall),
            if (cityMode.offline) const Text('Sunucuya ulaşılamıyor'),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: cityMode.isCrisis ? Colors.green : Colors.red,
              ),
              icon: Icon(cityMode.isCrisis ? Icons.check_circle : Icons.warning),
              label: Text(cityMode.isCrisis ? 'Kriz modunu kapat' : 'KRİZ MODUNU AÇ'),
              onPressed: () async {
                final next = cityMode.isCrisis ? CityMode.normal : CityMode.crisis;
                try {
                  await cityMode.change(next,
                      message: next == CityMode.crisis ? 'Deprem! En yakın toplanma alanına gidin.' : null);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
