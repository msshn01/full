import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/city_mode_service.dart';
import '../../../core/config.dart';
import '../data/panel_controller.dart';
import '../data/panel_models.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Sistem: sunucu bağlantısı, veri kaynakları ve asistanın bilgi tabanı.
class SystemPage extends StatefulWidget {
  const SystemPage({super.key});

  @override
  State<SystemPage> createState() => _SystemPageState();
}

class _SystemPageState extends State<SystemPage> {
  KnowledgeStatus? _kb;
  String? _kbError;
  bool _kbBusy = false;

  @override
  void initState() {
    super.initState();
    _loadKb();
  }

  Future<void> _loadKb({bool refresh = false}) async {
    setState(() {
      _kbBusy = true;
      _kbError = null;
    });
    try {
      final json = refresh
          ? await ApiClient.admin.post('/api/assistant/knowledge/refresh')
          : await ApiClient.admin.get('/api/assistant/knowledge');
      if (!mounted) return;
      setState(() => _kb = KnowledgeStatus.fromJson(json as Map<String, dynamic>));
      if (refresh && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bilgi tabanı güncellendi.')));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _kbError = e.statusCode == 401 || e.statusCode == 403
          ? 'Yetki hatası: panel anahtarı (ADMIN_KEY) yanlış.'
          : 'Bilgi tabanı durumu alınamadı (${e.statusCode}).');
    } catch (_) {
      if (!mounted) return;
      setState(() => _kbError = 'Sunucuya ulaşılamıyor.');
    } finally {
      if (mounted) setState(() => _kbBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<PanelController>();
    final city = context.watch<CityModeService>();

    Widget source(String label, String key, String endpoint) {
      final demo = data.demoSources.contains(key);
      return _StatusRow(
        label: label,
        detail: endpoint,
        ok: !demo,
        okText: 'Canlı',
        badText: 'Örnek veri',
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(title: 'Sistem', subtitle: 'Bağlantılar, veri kaynakları ve asistanın bilgi tabanı.'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PanelCard(
                  title: 'Bağlantı',
                  child: Column(children: [
                    _StatusRow(
                      label: 'Sunucu',
                      detail: AppConfig.apiBaseUrl,
                      ok: data.serverReachable,
                      okText: 'Bağlı',
                      badText: 'Ulaşılamıyor',
                    ),
                    _StatusRow(
                      label: 'Şehir modu',
                      detail: 'GET /api/city-mode · 5 sn\'de bir',
                      ok: !city.offline,
                      okText: city.isCrisis ? 'KRİZ' : 'Normal',
                      badText: 'Bilinmiyor',
                    ),
                    _StatusRow(
                      label: 'Son yenileme',
                      detail: '15 sn\'de bir otomatik',
                      ok: data.lastUpdated != null,
                      okText: formatTime(data.lastUpdated),
                      badText: '—',
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: Pt.gap),
              Expanded(
                child: PanelCard(
                  title: 'Veri kaynakları',
                  subtitle: 'Sunucuda henüz olmayan uçlar için örnek veri gösterilir',
                  child: Column(children: [
                    source('İhbarlar', 'reports', 'GET /api/reports'),
                    source('Güvenlik bildirimleri', 'safety', 'GET /api/safety-checks/summary'),
                    source('Toplanma alanları', 'assembly', 'GET /api/assembly-points'),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: Pt.gap),
          PanelCard(
            title: 'Asistan bilgi tabanı',
            subtitle: 'AFAD rehberleri, acil numaralar, belediye hizmetleri gibi sabit dokümanlar',
            trailing: OutlinedButton.icon(
              onPressed: _kbBusy ? null : () => _loadKb(refresh: true),
              icon: _kbBusy
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync, size: 17),
              label: const Text('Dokümanları yeniden yükle'),
            ),
            child: _kbError != null
                ? EmptyState(icon: Icons.cloud_off_outlined, text: _kbError!)
                : _kb == null
                    ? const Padding(
                        padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
                    : Row(
                        children: [
                          Expanded(
                            child: _Metric(
                              label: 'Arama türü',
                              value: _kb!.mode == 'VECTOR' ? 'Anlamsal (pgvector)' : 'Anahtar kelime',
                            ),
                          ),
                          Expanded(child: _Metric(label: 'Doküman', value: '${_kb!.documents}')),
                          Expanded(child: _Metric(label: 'Parça', value: '${_kb!.chunks}')),
                          Expanded(child: _Metric(label: 'Son eşitleme', value: formatDate(_kb!.lastSync))),
                          Expanded(flex: 2, child: _Metric(label: 'Sonuç', value: _kb!.result ?? '—')),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.detail,
    required this.ok,
    required this.okText,
    required this.badText,
  });

  final String label;
  final String detail;
  final bool ok;
  final String okText;
  final String badText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Pt.border))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5)),
                const SizedBox(height: 2),
                Text(detail, style: const TextStyle(color: Pt.ink3, fontSize: 12, fontFamily: 'monospace')),
              ],
            ),
          ),
          ok ? Pill(label: okText, color: Pt.success, dot: true) : Pill(label: badText, color: Pt.warning, dot: true),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Pt.ink3, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), maxLines: 2),
        ],
      ),
    );
  }
}
