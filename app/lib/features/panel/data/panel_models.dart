import '../../../core/models/report.dart';

class SafetyMessage {
  const SafetyMessage({required this.deviceId, required this.status,
    required this.needs, this.categories = const [], this.lat, this.lng, this.createdAt});

  final String deviceId;
  final String status;
  final List<String> needs;
  final List<String> categories;
  final double? lat;
  final double? lng;
  final DateTime? createdAt;

  factory SafetyMessage.fromJson(Map<String, dynamic> j) => SafetyMessage(
    deviceId: j['deviceId'] as String,
    status: j['status'] as String,
    needs: (j['needs'] as List).cast<String>(),
    categories: (j['categories'] as List? ?? const []).cast<String>(),
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
    createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? ''),
  );
}

/// Toplanma alanı (`GET /api/assembly-points`).
class AssemblyPoint {
  const AssemblyPoint({
    required this.name,
    required this.lat,
    required this.lng,
    this.neighborhood,
    this.capacity,
  });

  final String name;
  final String? neighborhood;
  final double lat;
  final double lng;
  final int? capacity;

  factory AssemblyPoint.fromJson(Map<String, dynamic> j) => AssemblyPoint(
        name: j['name'] as String? ?? 'Toplanma alanı',
        neighborhood: j['neighborhood'] as String?,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        capacity: (j['capacity'] as num?)?.toInt(),
      );
}

/// Yardım bekleyen tek bir kişi (haritada nokta).
class HelpPoint {
  const HelpPoint({required this.lat, required this.lng, this.needs = const [], this.createdAt, this.neighborhood});

  final double lat;
  final double lng;
  final List<String> needs;
  final DateTime? createdAt;
  final String? neighborhood;
}

/// Mahalle bazında güvenlik bildirimi sayıları.
class RegionSafety {
  const RegionSafety({required this.name, required this.safe, required this.needHelp});

  final String name;
  final int safe;
  final int needHelp;
}

/// `GET /api/safety-checks/summary` (Musa). Alan adları henüz kesinleşmediği için esnek okunur.
class SafetySummary {
  const SafetySummary({
    required this.safe,
    required this.needHelp,
    this.needs = const {},
    this.regions = const [],
    this.helpPoints = const [],
  });

  final int safe;
  final int needHelp;
  final Map<String, int> needs;
  final List<RegionSafety> regions;
  final List<HelpPoint> helpPoints;

  int get total => safe + needHelp;

  static const empty = SafetySummary(safe: 0, needHelp: 0);

  factory SafetySummary.fromJson(Map<String, dynamic> j) {
    int n(List<String> keys) {
      for (final k in keys) {
        final v = j[k];
        if (v is num) return v.toInt();
      }
      return 0;
    }

    final needs = <String, int>{};
    final rawNeeds = j['needs'] ?? j['byNeed'];
    if (rawNeeds is Map) {
      rawNeeds.forEach((k, v) {
        if (v is num) needs[k.toString()] = v.toInt();
      });
    }

    final regions = <RegionSafety>[];
    final rawRegions = j['regions'] ?? j['byNeighborhood'] ?? j['neighborhoods'];
    if (rawRegions is List) {
      for (final r in rawRegions.whereType<Map>()) {
        regions.add(RegionSafety(
          name: (r['name'] ?? r['neighborhood'] ?? r['region'] ?? '—').toString(),
          safe: (r['safe'] as num?)?.toInt() ?? (r['safeCount'] as num?)?.toInt() ?? 0,
          needHelp: (r['needHelp'] as num?)?.toInt() ?? (r['needHelpCount'] as num?)?.toInt() ?? 0,
        ));
      }
    }

    final points = <HelpPoint>[];
    final rawPoints = j['helpPoints'] ?? j['points'];
    if (rawPoints is List) {
      for (final p in rawPoints.whereType<Map>()) {
        if (p['lat'] is! num || p['lng'] is! num) continue;
        points.add(HelpPoint(
          lat: (p['lat'] as num).toDouble(),
          lng: (p['lng'] as num).toDouble(),
          needs: (p['needs'] as List?)?.map((e) => e.toString()).toList() ?? const [],
          createdAt: DateTime.tryParse(p['createdAt']?.toString() ?? ''),
        ));
      }
    }

    return SafetySummary(
      safe: n(['safe', 'safeCount', 'SAFE']),
      needHelp: n(['needHelp', 'needHelpCount', 'NEED_HELP']),
      needs: needs,
      regions: regions,
      helpPoints: points,
    );
  }
}

/// `GET /api/assistant/knowledge`
class KnowledgeStatus {
  const KnowledgeStatus(
      {required this.mode, required this.documents, required this.chunks, this.lastSync, this.result});

  final String mode;
  final int documents;
  final int chunks;
  final DateTime? lastSync;
  final String? result;

  factory KnowledgeStatus.fromJson(Map<String, dynamic> j) => KnowledgeStatus(
        mode: j['mode']?.toString() ?? '—',
        documents: (j['documents'] as num?)?.toInt() ?? 0,
        chunks: (j['chunks'] as num?)?.toInt() ?? 0,
        lastSync: DateTime.tryParse(j['lastSync']?.toString() ?? ''),
        result: j['lastSyncResult']?.toString(),
      );
}

/// Report değişmez; durum güncellemesi için kopya üretir.
Report reportWithStatus(Report r, String status) => Report(
      id: r.id,
      type: r.type,
      category: r.category,
      description: r.description,
      photoUrl: r.photoUrl,
      lat: r.lat,
      lng: r.lng,
      neighborhood: r.neighborhood,
      urgency: r.urgency,
      department: r.department,
      status: status,
      supportCount: r.supportCount,
      confidence: r.confidence,
      classificationSource: r.classificationSource,
      createdAt: r.createdAt,
    );
