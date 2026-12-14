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
        mode: '${j['mode'] ?? 'UNKNOWN'}',
        weather: TwinWeather.fromJson(_map(j['weather'])),
        summary: TwinSummary.fromJson(_map(j['summary'])),
        neighborhoods: _list(j['neighborhoods'])
            .map((e) => TwinNeighborhood.fromJson(_map(e)))
            .toList(),
        roads:
            _list(j['roads']).map((e) => TwinRoad.fromJson(_map(e))).toList(),
        reports: _list(j['reports'])
            .map((e) => TwinReport.fromJson(_map(e)))
            .toList(),
        helpPoints: _list(j['helpPoints'])
            .map((e) => TwinHelpPoint.fromJson(_map(e)))
            .toList(),
        assemblyPoints: _list(j['assemblyPoints'])
            .map((e) => TwinAssembly.fromJson(_map(e)))
            .toList(),
        notes: _strings(j['notes']),
      );
}

class TwinWeather {
  const TwinWeather(
      {this.airTempC,
      this.surfaceTempC,
      this.humidity,
      this.precip6hMm,
      this.snow6hCm,
      this.source = 'UNKNOWN',
      this.fetchedAt,
      this.observedAt});
  final double? airTempC, surfaceTempC, precip6hMm, snow6hCm;
  final int? humidity;
  final String source;
  final DateTime? fetchedAt, observedAt;
  bool get usable =>
      !{'UNKNOWN', 'STALE', 'INCOMPLETE', 'HISTORY_UNAVAILABLE'}
          .contains(source) &&
      (airTempC != null || surfaceTempC != null);
  factory TwinWeather.fromJson(Map<String, dynamic> j) => TwinWeather(
      airTempC: _numOrNull(j['airTempC']),
      surfaceTempC: _numOrNull(j['surfaceTempC']),
      humidity: _numOrNull(j['humidity'])?.round(),
      precip6hMm: _numOrNull(j['precip6hMm']),
      snow6hCm: _numOrNull(j['snow6hCm']),
      source: '${j['source'] ?? 'UNKNOWN'}',
      fetchedAt: DateTime.tryParse('${j['fetchedAt']}'),
      observedAt: DateTime.tryParse('${j['observedAt']}'));
}

class TwinSummary {
  const TwinSummary(
      {this.openReports = 0,
      this.urgentReports = 0,
      this.needHelp = 0,
      this.safe = 0,
      this.icyRoads = 0,
      this.heavyTrafficRoads = 0,
      this.highRiskNeighborhoods = 0,
      this.closedRoads = 0});

  final int openReports,
      urgentReports,
      needHelp,
      safe,
      icyRoads,
      heavyTrafficRoads,
      highRiskNeighborhoods,
      closedRoads;

  factory TwinSummary.fromJson(Map<String, dynamic> j) => TwinSummary(
        openReports: _int(j['openReports']),
        urgentReports: _int(j['urgentReports']),
        needHelp: _int(j['needHelp']),
        safe: _int(j['safe']),
        icyRoads: _int(j['icyRoads']),
        heavyTrafficRoads: _int(j['heavyTrafficRoads']),
        highRiskNeighborhoods: _int(j['highRiskNeighborhoods']),
        closedRoads: _int(j['closedRoads']),
      );
}

class TwinRoad {
  const TwinRoad(
      {required this.id,
      required this.name,
      required this.roadClass,
      required this.points,
      required this.condition,
      required this.conditionReasons,
      required this.traffic,
      required this.trafficReasons,
      this.mark});

  final String id, name, roadClass, condition, traffic;
  final List<LatLng> points;
  final List<String> conditionReasons, trafficReasons;

  /// Panelden elle konmuş işaret (yoksa null).
  final RoadMark? mark;

  bool get major => roadClass == 'trunk' || roadClass == 'primary';

  factory TwinRoad.fromJson(Map<String, dynamic> j) => TwinRoad(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        roadClass: '${j['roadClass'] ?? ''}',
        points: _points(j['points']),
        condition: '${j['condition'] ?? 'UNKNOWN'}',
        conditionReasons: _strings(j['conditionReasons']),
        traffic: '${j['traffic'] ?? 'UNKNOWN'}',
        trafficReasons: _strings(j['trafficReasons']),
        mark: j['mark'] is Map<String, dynamic>
            ? RoadMark.fromJson(j['mark'] as Map<String, dynamic>)
            : null,
      );
}

/// Elle yol işareti. kind: CLOSED, ICE, SNOW.
class RoadMark {
  const RoadMark(
      {required this.id,
      required this.kind,
      this.note,
      this.createdAt,
      this.expiresAt});

  final int id;
  final String kind;
  final String? note;
  final DateTime? createdAt, expiresAt;

  factory RoadMark.fromJson(Map<String, dynamic> j) => RoadMark(
        id: _int(j['id']),
        kind: '${j['kind'] ?? ''}',
        note: j['note'] as String?,
        createdAt: DateTime.tryParse('${j['createdAt']}'),
        expiresAt: DateTime.tryParse('${j['expiresAt']}'),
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
  final int population,
      openReports,
      urgentReports,
      needHelp,
      safe,
      icyRoads,
      heavyTrafficRoads,
      riskScore;
  final double avgUrgency;
  final String? nearestAssembly;
  final double? nearestAssemblyKm, assemblyCapacityRatio;
  final List<String> riskReasons;

  factory TwinNeighborhood.fromJson(Map<String, dynamic> j) {
    final c = _list(j['center']);
    return TwinNeighborhood(
      id: '${j['id']}',
      name: '${j['name'] ?? ''}',
      center:
          c.length >= 2 ? LatLng(_num(c[0]), _num(c[1])) : const LatLng(0, 0),
      polygons: _list(j['polygons'])
          .map((poly) => _list(poly).map(_points).toList())
          .toList(),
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
      riskLevel: '${j['riskLevel'] ?? 'UNKNOWN'}',
      riskReasons: _strings(j['riskReasons']),
    );
  }
}

class TwinReport {
  const TwinReport(
      {required this.id,
      required this.category,
      required this.description,
      required this.urgency,
      required this.status,
      required this.point,
      this.createdAt});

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
  const TwinHelpPoint(
      {required this.point, required this.needs, this.createdAt});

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

Map<String, dynamic> _map(Object? o) =>
    o is Map<String, dynamic> ? o : const {};
List<dynamic> _list(Object? o) => o is List ? o : const [];
List<String> _strings(Object? o) => _list(o).map((e) => '$e').toList();
double _num(Object? o) => o is num ? o.toDouble() : 0;
double? _numOrNull(Object? o) => o is num ? o.toDouble() : null;
int _int(Object? o) => o is num ? o.round() : 0;
List<LatLng> _points(Object? o) => [
      for (final p in _list(o))
        if (p is List && p.length >= 2) LatLng(_num(p[0]), _num(p[1])),
    ];

// ------------------------------------------------------------------ Deprem senaryosu

/// `POST /api/panel/twin/simulate` cevabı.
class QuakeResult {
  QuakeResult({
    required this.scenario,
    required this.totals,
    required this.neighborhoods,
    required this.roads,
    required this.assemblyPoints,
    required this.priorities,
    required this.notes,
  });

  final QuakeScenario scenario;
  final QuakeTotals totals;
  final List<QuakeHood> neighborhoods;
  final Map<String, QuakeRoad> roads;
  final List<QuakeAssembly> assemblyPoints;
  final List<String> priorities;
  final List<String> notes;

  factory QuakeResult.fromJson(Map<String, dynamic> j) => QuakeResult(
        scenario: QuakeScenario.fromJson(_map(j['scenario'])),
        totals: QuakeTotals.fromJson(_map(j['totals'])),
        neighborhoods: _list(j['neighborhoods'])
            .map((e) => QuakeHood.fromJson(_map(e)))
            .toList(),
        roads: {
          for (final e in _list(j['roads']))
            '${_map(e)['id']}': QuakeRoad(
              mmi: _num(_map(e)['mmi']),
              risk: '${_map(e)['risk'] ?? 'LOW'}',
              reason: '${_map(e)['reason'] ?? ''}',
            ),
        },
        assemblyPoints: _list(j['assemblyPoints'])
            .map((e) => QuakeAssembly.fromJson(_map(e)))
            .toList(),
        priorities: _strings(j['priorities']),
        notes: _strings(j['notes']),
      );
}

class QuakeScenario {
  const QuakeScenario(
      {required this.preset,
      required this.label,
      required this.epicenter,
      required this.magnitude,
      required this.depthKm,
      required this.localHour,
      required this.cityCenterMmi,
      required this.cityCenterRoman});

  final String preset, label, cityCenterRoman;
  final LatLng epicenter;
  final double magnitude, depthKm, cityCenterMmi;
  final int localHour;

  factory QuakeScenario.fromJson(Map<String, dynamic> j) => QuakeScenario(
        preset: '${j['preset'] ?? ''}',
        label: '${j['label'] ?? ''}',
        epicenter: LatLng(_num(j['lat']), _num(j['lng'])),
        magnitude: _num(j['magnitude']),
        depthKm: _num(j['depthKm']),
        localHour: _int(j['localHour']),
        cityCenterMmi: _num(j['cityCenterMmi']),
        cityCenterRoman: '${j['cityCenterRoman'] ?? ''}',
      );
}

class QuakeTotals {
  const QuakeTotals(
      {this.population = 0,
      this.trapped = 0,
      this.injured = 0,
      this.needShelter = 0,
      this.severeNeighborhoods = 0,
      this.roadsHighRisk = 0,
      this.shelterCapacity,
      this.shelterGap,
      this.knownAssemblyCapacity = 0,
      this.assemblyCapacityComplete = false});
  final int population,
      trapped,
      injured,
      needShelter,
      severeNeighborhoods,
      roadsHighRisk,
      knownAssemblyCapacity;
  final int? shelterCapacity, shelterGap;
  final bool assemblyCapacityComplete;
  factory QuakeTotals.fromJson(Map<String, dynamic> j) => QuakeTotals(
      population: _int(j['population']),
      trapped: _int(j['trapped']),
      injured: _int(j['injured']),
      needShelter: _int(j['needShelter']),
      severeNeighborhoods: _int(j['severeNeighborhoods']),
      roadsHighRisk: _int(j['roadsHighRisk']),
      shelterCapacity: _numOrNull(j['shelterCapacity'])?.round(),
      shelterGap: _numOrNull(j['shelterGap'])?.round(),
      knownAssemblyCapacity: _int(j['knownAssemblyCapacity']),
      assemblyCapacityComplete: j['assemblyCapacityComplete'] == true);
}

class QuakeHood {
  const QuakeHood(
      {required this.id,
      required this.name,
      required this.population,
      required this.mmi,
      required this.mmiRoman,
      required this.distanceKm,
      required this.heavyDamageShare,
      required this.moderateDamageShare,
      required this.trapped,
      required this.injured,
      required this.needShelter,
      this.assignedAssembly,
      required this.severity,
      required this.rank});

  final String id, name, mmiRoman, severity;
  final int population, trapped, injured, needShelter, rank;
  final double mmi, distanceKm, heavyDamageShare, moderateDamageShare;
  final String? assignedAssembly;

  factory QuakeHood.fromJson(Map<String, dynamic> j) => QuakeHood(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        population: _int(j['population']),
        mmi: _num(j['mmi']),
        mmiRoman: '${j['mmiRoman'] ?? ''}',
        distanceKm: _num(j['distanceKm']),
        heavyDamageShare: _num(j['heavyDamageShare']),
        moderateDamageShare: _num(j['moderateDamageShare']),
        trapped: _int(j['trapped']),
        injured: _int(j['injured']),
        needShelter: _int(j['needShelter']),
        assignedAssembly: j['assignedAssembly'] as String?,
        severity: '${j['severity'] ?? 'LOW'}',
        rank: _int(j['rank']),
      );
}

class QuakeRoad {
  const QuakeRoad(
      {required this.mmi, required this.risk, required this.reason});

  final double mmi;
  final String risk, reason;
}

class QuakeAssembly {
  const QuakeAssembly(
      {required this.name,
      required this.point,
      this.capacity,
      required this.demand,
      this.loadRatio});

  final String name;
  final LatLng point;
  final int? capacity;
  final int demand;
  final double? loadRatio;

  factory QuakeAssembly.fromJson(Map<String, dynamic> j) => QuakeAssembly(
        name: '${j['name'] ?? ''}',
        point: LatLng(_num(j['lat']), _num(j['lng'])),
        capacity: _numOrNull(j['capacity'])?.round(),
        demand: _int(j['demand']),
        loadRatio: _numOrNull(j['loadRatio']),
      );
}

/// Hazır senaryolar (sunucudaki `QuakeSimulation.PRESETS` ile aynı kimlikler).
class QuakePreset {
  const QuakePreset(this.id, this.label, this.magnitude, this.depthKm,
      this.localHour, this.epicenter);

  final String id, label;
  final double magnitude, depthKm;
  final int localHour;
  final LatLng epicenter;

  static const all = [
    QuakePreset('ERZINCAN_1992', '1992 girdileri · temsili', 6.8, 10, 19,
        LatLng(39.71, 39.63)),
    QuakePreset('NAF_72_NIGHT', 'Şehrin altında M7.2, gece', 7.2, 12, 3,
        LatLng(39.745, 39.50)),
    QuakePreset(
        'MODERATE_58', 'Batıda M5.8, gündüz', 5.8, 8, 14, LatLng(39.78, 39.30)),
  ];
}

// ------------------------------------------------------------------ Zaman çizelgesi

/// `GET /api/panel/twin/timeline?hours=` cevabı.
class TwinTimeline {
  const TwinTimeline(
      {required this.from,
      required this.to,
      required this.bucketMinutes,
      required this.buckets,
      required this.events});

  final DateTime from, to;
  final int bucketMinutes;
  final List<TimelineBucket> buckets;
  final List<TimelineEvent> events;

  factory TwinTimeline.fromJson(Map<String, dynamic> j) => TwinTimeline(
        from: DateTime.tryParse('${j['from']}') ?? DateTime.now(),
        to: DateTime.tryParse('${j['to']}') ?? DateTime.now(),
        bucketMinutes:
            _int(j['bucketMinutes']) == 0 ? 60 : _int(j['bucketMinutes']),
        buckets: _list(j['buckets']).map((e) {
          final b = _map(e);
          return TimelineBucket(
            start: DateTime.tryParse('${b['start']}') ?? DateTime.now(),
            newReports: _int(b['newReports']),
            urgentReports: _int(b['urgentReports']),
            needHelp: _int(b['needHelp']),
            safe: _int(b['safe']),
          );
        }).toList(),
        events: _list(j['events']).map((e) {
          final v = _map(e);
          return TimelineEvent(
            at: DateTime.tryParse('${v['at']}') ?? DateTime.now(),
            category: '${v['category'] ?? ''}',
            urgency: _int(v['urgency']),
          );
        }).toList(),
      );
}

class TimelineBucket {
  const TimelineBucket(
      {required this.start,
      required this.newReports,
      required this.urgentReports,
      required this.needHelp,
      required this.safe});

  final DateTime start;
  final int newReports, urgentReports, needHelp, safe;
}

class TimelineEvent {
  const TimelineEvent(
      {required this.at, required this.category, required this.urgency});

  final DateTime at;
  final String category;
  final int urgency;
}
