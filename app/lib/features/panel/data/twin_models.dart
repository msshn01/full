import 'package:latlong2/latlong.dart';

/// `GET /api/panel/twin` cevabı. Koordinatlar sunucudan [lat, lng] gelir.
class TwinSnapshot {
  TwinSnapshot({
    required this.at,
    required this.live,
    required this.mode,
    required this.weather,
    required this.summary,
    required this.neighborhoods,
    required this.roads,
    required this.reports,
    required this.helpPoints,
    required this.assemblyPoints,
    required this.notes,
  });

  final DateTime at;
  final bool live;
  final String mode;
  final TwinWeather weather;
  final TwinSummary summary;
  final List<TwinNeighborhood> neighborhoods;
  final List<TwinRoad> roads;
  final List<TwinReport> reports;
  final List<TwinHelpPoint> helpPoints;
  final List<TwinAssembly> assemblyPoints;
  final List<String> notes;

  factory TwinSnapshot.fromJson(Map<String, dynamic> j) => TwinSnapshot(
        at: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
        live: j['live'] == true,
        mode: '${j['mode'] ?? 'NORMAL'}',
        weather: TwinWeather.fromJson(_map(j['weather'])),
        summary: TwinSummary.fromJson(_map(j['summary'])),
        neighborhoods: _list(j['neighborhoods']).map((e) => TwinNeighborhood.fromJson(_map(e))).toList(),
        roads: _list(j['roads']).map((e) => TwinRoad.fromJson(_map(e))).toList(),
        reports: _list(j['reports']).map((e) => TwinReport.fromJson(_map(e))).toList(),
        helpPoints: _list(j['helpPoints']).map((e) => TwinHelpPoint.fromJson(_map(e))).toList(),
        assemblyPoints: _list(j['assemblyPoints']).map((e) => TwinAssembly.fromJson(_map(e))).toList(),
        notes: _strings(j['notes']),
      );
}

class TwinWeather {
  const TwinWeather({this.airTempC, this.surfaceTempC, this.humidity, this.precip6hMm = 0, this.snow6hCm = 0,
      this.source = 'UNKNOWN'});

  final double? airTempC;
  final double? surfaceTempC;
  final int? humidity;
  final double precip6hMm;
  final double snow6hCm;
  final String source;

  factory TwinWeather.fromJson(Map<String, dynamic> j) => TwinWeather(
        airTempC: _numOrNull(j['airTempC']),
        surfaceTempC: _numOrNull(j['surfaceTempC']),
        humidity: _numOrNull(j['humidity'])?.round(),
        precip6hMm: _numOrNull(j['precip6hMm']) ?? 0,
        snow6hCm: _numOrNull(j['snow6hCm']) ?? 0,
        source: '${j['source'] ?? 'UNKNOWN'}',
      );
}

class TwinSummary {
  const TwinSummary({this.openReports = 0, this.urgentReports = 0, this.needHelp = 0, this.safe = 0,
      this.icyRoads = 0, this.heavyTrafficRoads = 0, this.highRiskNeighborhoods = 0});

  final int openReports, urgentReports, needHelp, safe, icyRoads, heavyTrafficRoads, highRiskNeighborhoods;

  factory TwinSummary.fromJson(Map<String, dynamic> j) => TwinSummary(
        openReports: _int(j['openReports']),
        urgentReports: _int(j['urgentReports']),
        needHelp: _int(j['needHelp']),
        safe: _int(j['safe']),
        icyRoads: _int(j['icyRoads']),
        heavyTrafficRoads: _int(j['heavyTrafficRoads']),
        highRiskNeighborhoods: _int(j['highRiskNeighborhoods']),
      );
}

class TwinRoad {
  const TwinRoad({required this.id, required this.name, required this.roadClass, required this.points,
      required this.condition, required this.conditionReasons, required this.traffic, required this.trafficReasons});

  final String id, name, roadClass, condition, traffic;
  final List<LatLng> points;
  final List<String> conditionReasons, trafficReasons;

  bool get major => roadClass == 'trunk' || roadClass == 'primary';

  factory TwinRoad.fromJson(Map<String, dynamic> j) => TwinRoad(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        roadClass: '${j['roadClass'] ?? ''}',
        points: _points(j['points']),
        condition: '${j['condition'] ?? 'NORMAL'}',
        conditionReasons: _strings(j['conditionReasons']),
        traffic: '${j['traffic'] ?? 'FREE'}',
        trafficReasons: _strings(j['trafficReasons']),
      );
}

class TwinNeighborhood {
  const TwinNeighborhood({
    required this.id,
    required this.name,
    required this.center,
    required this.polygons,
    required this.population,
    required this.openReports,
    required this.urgentReports,
    required this.avgUrgency,
    required this.needHelp,
    required this.safe,
    required this.icyRoads,
    required this.heavyTrafficRoads,
    this.nearestAssembly,
    this.nearestAssemblyKm,
    this.assemblyCapacityRatio,
    required this.riskScore,
    required this.riskLevel,
    required this.riskReasons,
  });

  final String id, name, riskLevel;
  final LatLng center;
  final List<List<List<LatLng>>> polygons;
  final int population, openReports, urgentReports, needHelp, safe, icyRoads, heavyTrafficRoads, riskScore;
  final double avgUrgency;
  final String? nearestAssembly;
  final double? nearestAssemblyKm, assemblyCapacityRatio;
  final List<String> riskReasons;

  factory TwinNeighborhood.fromJson(Map<String, dynamic> j) {
    final c = _list(j['center']);
    return TwinNeighborhood(
      id: '${j['id']}',
      name: '${j['name'] ?? ''}',
      center: c.length >= 2 ? LatLng(_num(c[0]), _num(c[1])) : const LatLng(0, 0),
      polygons: _list(j['polygons']).map((poly) => _list(poly).map(_points).toList()).toList(),
      population: _int(j['population']),
      openReports: _int(j['openReports']),
      urgentReports: _int(j['urgentReports']),
      avgUrgency: _num(j['avgUrgency']),
      needHelp: _int(j['needHelp']),
      safe: _int(j['safe']),
      icyRoads: _int(j['icyRoads']),
      heavyTrafficRoads: _int(j['heavyTrafficRoads']),
      nearestAssembly: j['nearestAssembly'] as String?,
      nearestAssemblyKm: _numOrNull(j['nearestAssemblyKm']),
      assemblyCapacityRatio: _numOrNull(j['assemblyCapacityRatio']),
      riskScore: _int(j['riskScore']),
      riskLevel: '${j['riskLevel'] ?? 'LOW'}',
      riskReasons: _strings(j['riskReasons']),
    );
  }
}

class TwinReport {
  const TwinReport({required this.id, required this.category, required this.description, required this.urgency,
      required this.status, required this.point, this.createdAt});

  final int id, urgency;
  final String category, description, status;
  final LatLng point;
  final DateTime? createdAt;

  factory TwinReport.fromJson(Map<String, dynamic> j) => TwinReport(
        id: _int(j['id']),
        category: '${j['category'] ?? ''}',
        description: '${j['description'] ?? ''}',
        urgency: _int(j['urgency']),
        status: '${j['status'] ?? ''}',
        point: LatLng(_num(j['lat']), _num(j['lng'])),
        createdAt: DateTime.tryParse('${j['createdAt']}'),
      );
}

class TwinHelpPoint {
  const TwinHelpPoint({required this.point, required this.needs, this.createdAt});

  final LatLng point;
  final List<String> needs;
  final DateTime? createdAt;

  factory TwinHelpPoint.fromJson(Map<String, dynamic> j) => TwinHelpPoint(
        point: LatLng(_num(j['lat']), _num(j['lng'])),
        needs: _strings(j['needs']),
        createdAt: DateTime.tryParse('${j['createdAt']}'),
      );
}

class TwinAssembly {
  const TwinAssembly({required this.name, required this.point, this.capacity});

  final String name;
  final LatLng point;
  final int? capacity;

  factory TwinAssembly.fromJson(Map<String, dynamic> j) => TwinAssembly(
        name: '${j['name'] ?? ''}',
        point: LatLng(_num(j['lat']), _num(j['lng'])),
        capacity: _numOrNull(j['capacity'])?.round(),
      );
}

Map<String, dynamic> _map(Object? o) => o is Map<String, dynamic> ? o : const {};
List<dynamic> _list(Object? o) => o is List ? o : const [];
List<String> _strings(Object? o) => _list(o).map((e) => '$e').toList();
double _num(Object? o) => o is num ? o.toDouble() : 0;
double? _numOrNull(Object? o) => o is num ? o.toDouble() : null;
int _int(Object? o) => o is num ? o.round() : 0;
List<LatLng> _points(Object? o) => [
      for (final p in _list(o))
        if (p is List && p.length >= 2) LatLng(_num(p[0]), _num(p[1])),
    ];
