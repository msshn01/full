/// Elektrik / su / doğalgaz kesintileri.
/// Dağıtım şirketlerinin açık API'si olmadığı için ÖRNEK VERİDİR (seed).
/// Firebase kurulunca belediye panelinden girilen kesintiler buraya bağlanabilir.
enum OutageType { electricity, water, gas }

extension OutageTypeInfo on OutageType {
  String get label => switch (this) {
        OutageType.electricity => 'Elektrik',
        OutageType.water => 'Su',
        OutageType.gas => 'Doğalgaz',
      };
}

class Outage {
  Outage({
    required this.type,
    required this.area,
    required this.start,
    required this.end,
    required this.reason,
    required this.provider,
  });

  final OutageType type;
  final String area; // mahalle / ilçe
  final DateTime start;
  final DateTime end;
  final String reason;
  final String provider;

  bool isOngoing(DateTime now) => !now.isBefore(start) && now.isBefore(end);
  bool isPlanned(DateTime now) => now.isBefore(start);

  Map<String, dynamic> toJson() => {
        'tur': type.label,
        'bolge': area,
        'baslangic': start.toIso8601String(),
        'bitis': end.toIso8601String(),
        'sebep': reason,
        'kurum': provider,
        'durum': isOngoing(DateTime.now()) ? 'suruyor' : 'planli',
      };
}

class OutagesData {
  OutagesData({required this.items, required this.updatedAt});

  /// Bitmiş kesintiler çıkarılmış, önce sürenler sonra planlılar.
  final List<Outage> items;
  final DateTime updatedAt;
  final bool isSample = true;

  List<Outage> get ongoing => items.where((o) => o.isOngoing(DateTime.now())).toList();
  List<Outage> get planned => items.where((o) => o.isPlanned(DateTime.now())).toList();

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'suruyor': ongoing.map((o) => o.toJson()).toList(),
        'planli': planned.map((o) => o.toJson()).toList(),
      };
}

/// Örnek kesintiler. Saatler "şimdi"ye göre üretilir: demo hangi saatte yapılırsa
/// yapılsın bir tane süren, birkaç tane planlı kesinti görünür.
List<Outage> seedOutages(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  final thisHour = DateTime(now.year, now.month, now.day, now.hour);
  return [
    Outage(
      type: OutageType.electricity,
      area: 'Fatih ve Kızılay mahalleleri',
      start: thisHour.subtract(const Duration(hours: 1)),
      end: thisHour.add(const Duration(hours: 2)),
      reason: 'Şebeke bakım çalışması',
      provider: 'Elektrik dağıtım şirketi',
    ),
    Outage(
      type: OutageType.water,
      area: 'Ergenekon Mahallesi',
      start: tomorrow.add(const Duration(hours: 9)),
      end: tomorrow.add(const Duration(hours: 15)),
      reason: 'Ana boru hattı tamiri',
      provider: 'Erzincan Belediyesi Su İşleri',
    ),
    Outage(
      type: OutageType.electricity,
      area: 'Üzümlü ilçesi, bazı köyler',
      start: tomorrow.add(const Duration(days: 1, hours: 13)),
      end: tomorrow.add(const Duration(days: 1, hours: 16)),
      reason: 'Hat yenileme',
      provider: 'Elektrik dağıtım şirketi',
    ),
  ];
}

/// Asistan aracı: `getOutages`.
Future<OutagesData> getOutages({bool forceRefresh = false}) async {
  final now = DateTime.now();
  final items = seedOutages(now).where((o) => o.end.isAfter(now)).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  return OutagesData(items: items, updatedAt: now);
}
