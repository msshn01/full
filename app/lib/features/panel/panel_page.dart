import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/city_mode_service.dart';
import '../../core/models/city_state.dart';
import 'announcements/announcement_section.dart';

/// Belediye / AFAD web paneli (sahibi: Temel).
/// İhbar haritası + kuyruk, kriz modu aç/kapat, kriz görünümü, duyurular.
class PanelPage extends StatelessWidget {
  const PanelPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ŞehirAsistan — Belediye / AFAD Paneli')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: const [
              _CityModeCard(),
              SizedBox(height: 16),
              AnnouncementSection(),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityModeCard extends StatelessWidget {
  const _CityModeCard();

  @override
  Widget build(BuildContext context) {
    final cityMode = context.watch<CityModeService>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Şehir modu: ${cityMode.isCrisis ? "KRİZ" : "NORMAL"}',
                      style: Theme.of(context).textTheme.headlineSmall),
                  if (cityMode.offline) const Text('Sunucuya ulaşılamıyor'),
                ],
              ),
            ),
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
