import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api_client.dart';
import '../../../core/models/categories.dart';
import '../../../core/models/report.dart';
import 'demo_data.dart';
import 'panel_models.dart';

/// Panelin bütün verisi. 15 saniyede bir sunucudan yenilenir.
///
/// Her kaynak ayrı yüklenir: ihbarlar (İzzet), güvenlik bildirimleri (Musa), toplanma alanları (Musa).
/// Bir uç henüz yoksa ya da sunucu kapalıysa o kaynak için örnek veri gösterilir ve
/// [demoSources] içine yazılır; panel bunu ekranda "Örnek veri" olarak belirtir. Demo hiçbir koşulda boş kalmaz.
class PanelController extends ChangeNotifier {
  PanelController({ApiClient? client}) : _client = client ?? ApiClient.admin;

  final ApiClient _client;
  Timer? _timer;

  static const refreshInterval = Duration(seconds: 15);
  static const centerLat = 39.7500;
  static const centerLng = 39.4920;

  List<Report> reports = const [];
  SafetySummary safety = SafetySummary.empty;
  List<SafetyMessage> safetyMessages = const [];
  String? safetyMessagesError;
  List<AssemblyPoint> assemblyPoints = const [];

  bool loading = true;
  bool serverReachable = true;
  DateTime? lastUpdated;

  /// Örnek veriyle gösterilen kaynaklar: 'reports', 'safety', 'assembly'.
  final Set<String> demoSources = {};
  bool get usingDemo => demoSources.isNotEmpty;

  /// Örnek veride yapılan durum değişiklikleri yenilemede kaybolmasın.
  final Map<int, String> _localStatus = {};

  void start() {
    refresh();
    _timer ??= Timer.periodic(refreshInterval, (_) => refresh());
  }

  Future<void> refresh() async {
    final results = await Future.wait([_loadReports(), _loadSafety(), _loadAssembly(), _loadSafetyMessages()]);
    serverReachable = results.any((ok) => ok);
    loading = false;
    lastUpdated = DateTime.now();
    notifyListeners();
  }

  /// true: sunucu cevap verdi (uç olmasa bile).
  Future<bool> _loadReports() async {
    try {
      final list = await _client.get('/api/reports') as List<dynamic>;
      reports = list.map((e) => Report.fromJson(e as Map<String, dynamic>)).toList();
      demoSources.remove('reports');
      return true;
    } catch (e) {
      final reached = e is ApiException;
      final hadRealData = !loading && !demoSources.contains('reports') && reports.isNotEmpty;
      // Geçici bağlantı kopukluğu: son gerçek veri ekranda kalsın.
      if (hadRealData && !reached) return false;
      if (!demoSources.contains('reports')) reports = DemoData.reports();
      reports = [
        for (final r in reports) _localStatus.containsKey(r.id) ? reportWithStatus(r, _localStatus[r.id]!) : r
      ];
      demoSources.add('reports');
      return reached;
    }
  }

  Future<bool> _loadSafety() async {
    try {
      final json = await _client.get('/api/safety-checks/summary') as Map<String, dynamic>;
      safety = SafetySummary.fromJson(json);
      demoSources.remove('safety');
      return true;
    } catch (e) {
      if (!demoSources.contains('safety') || safety.total == 0) safety = DemoData.safety();
      demoSources.add('safety');
      return e is ApiException;
    }
  }

  Future<bool> _loadSafetyMessages() async {
    try {
      final list = await _client.get('/api/safety-checks', query: {'limit': 100}) as List<dynamic>;
      safetyMessages = list.map((e) => SafetyMessage.fromJson(e as Map<String, dynamic>)).toList();
      safetyMessagesError = null;
      return true;
    } catch (e) {
      safetyMessagesError = e is ApiException && (e.statusCode == 401 || e.statusCode == 403)
          ? 'Mesajları görmek için panel anahtarını kontrol edin.'
          : 'Acil durum mesajları yenilenemedi. Görünen kayıtlar güncel olmayabilir.';
      return e is ApiException;
    }
  }

  Future<bool> _loadAssembly() async {
    try {
      final list =
          await _client.get('/api/assembly-points', query: {'lat': centerLat, 'lng': centerLng}) as List<dynamic>;
      assemblyPoints = list.map((e) => AssemblyPoint.fromJson(e as Map<String, dynamic>)).toList();
      demoSources.remove('assembly');
      return true;
    } catch (e) {
      assemblyPoints = DemoData.assemblyPoints();
      demoSources.add('assembly');
      return e is ApiException;
    }
  }

  /// `PATCH /api/reports/{id}/status`. Örnek veride yalnızca panelde değişir.
  Future<void> updateStatus(Report report, String status) async {
    final id = report.id;
    if (id == null) return;
    if (!demoSources.contains('reports')) {
      await _client.patch('/api/reports/$id/status', {'status': status});
    } else {
      _localStatus[id] = status;
    }
    reports = [for (final r in reports) r.id == id ? reportWithStatus(r, status) : r];
    notifyListeners();
  }

  // ---- Türetilmiş değerler (ekranlar kullanır) ----

  List<Report> get openReports => reports.where((r) => r.status != ReportStatuses.resolved).toList();

  List<Report> get urgentQueue {
    final list = openReports.where((r) => r.urgency >= 4).toList()
      ..sort((a, b) {
        final u = b.urgency.compareTo(a.urgency);
        if (u != 0) return u;
        return (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0));
      });
    return list;
  }

  int get todayCount {
    final now = DateTime.now();
    return reports.where((r) {
      final c = r.createdAt?.toLocal();
      return c != null && c.year == now.year && c.month == now.month && c.day == now.day;
    }).length;
  }

  double get resolvedRatio =>
      reports.isEmpty ? 0 : reports.where((r) => r.status == ReportStatuses.resolved).length / reports.length;

  List<(String, int)> countBy(Iterable<Report> source, String Function(Report) key) {
    final m = <String, int>{};
    for (final r in source) {
      final k = key(r);
      m[k] = (m[k] ?? 0) + 1;
    }
    final list = m.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => b.$2.compareTo(a.$2));
    return list;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
