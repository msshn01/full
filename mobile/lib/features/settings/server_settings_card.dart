import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/server/city_mode_sync.dart';
import '../../core/server/server_config.dart';
import '../../core/services.dart';

/// Ayarlar → "Sunucu bağlantısı": laptoptaki Spring sunucusunun adresi.
/// Demo günü laptopun IP'si değişirse uygulamayı yeniden derlemeden buradan girilir.
class ServerSettingsCard extends StatefulWidget {
  const ServerSettingsCard({super.key});

  @override
  State<ServerSettingsCard> createState() => _ServerSettingsCardState();
}

class _ServerSettingsCardState extends State<ServerSettingsCard> {
  late final AppServices _services = ServicesScope.of(context);
  late final TextEditingController _url = TextEditingController(
    text: _services.config.baseUrl,
  );
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _saveAndCheck() async {
    FocusScope.of(context).unfocus();
    final ok = await _services.config.setBaseUrl(_url.text);
    if (!ok) {
      setState(() => _error = 'Adres geçersiz. Örnek: 192.168.43.10:8080');
      return;
    }
    _url.text = _services.config.baseUrl;
    setState(() {
      _error = null;
      _checking = true;
    });
    _services.cityModeSync.reset();
    await _services.cityModeSync.poll();
    await registerDevice(_services.api);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder<bool?>(
            valueListenable: _services.cityModeSync.reachable,
            builder: (context, reachable, _) {
              final (icon, color, label) = switch (_checking
                  ? null
                  : reachable) {
                true => (
                  Icons.cloud_done_rounded,
                  AppColors.success,
                  'Sunucuya bağlı',
                ),
                false => (
                  Icons.cloud_off_rounded,
                  AppColors.danger,
                  'Sunucuya bağlanılamadı: yerel veri kullanılıyor',
                ),
                null => (
                  Icons.cloud_sync_rounded,
                  scheme.onSurfaceVariant,
                  'Bağlantı kontrol ediliyor…',
                ),
              };
              return Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Icon(icon, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: text.titleSmall?.copyWith(color: color),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Sunucu adresi',
              hintText: 'Örnek: 192.168.43.10:8080',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _saveAndCheck(),
          ),
          const SizedBox(height: 8),
          Text(
            'Laptop ve telefon aynı ağda olmalı (telefonun hotspot\'u önerilir). '
            'Boş bırakılırsa varsayılan adres kullanılır: ${ServerConfig.defaultBaseUrl}',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSpacing.minTouch),
            ),
            onPressed: _checking ? null : _saveAndCheck,
            icon: const Icon(Icons.wifi_tethering_rounded),
            label: const Text('Kaydet ve bağlantıyı dene'),
          ),
        ],
      ),
    );
  }
}
