/// Belediye otobüs hatları ve sonraki sefer saatleri.
/// Açık bir toplu taşıma API'si olmadığı için hatlar ÖRNEK VERİDİR (seed);
/// sonraki seferler, ilk/son sefer ve sefer aralığından hesaplanır.
class BusLine {
  const BusLine({
    required this.code,
    required this.name,
    required this.route,
    required this.first,
    required this.last,
    required this.everyMinutes,
  });

  final String code;
  final String name;
  final String route;
  final Duration first; // gün başından itibaren (06:30 → 6s 30dk)
  final Duration last;
  final int everyMinutes;

  /// [now] sonrasındaki en fazla [count] sefer. Bugünkü seferler bittiyse boş liste.
  List<DateTime> nextDepartures(DateTime now, {int count = 2}) {
    final day = DateTime(now.year, now.month, now.day);
    final out = <DateTime>[];
    for (var t = day.add(first); !t.isAfter(day.add(last)); t = t.add(Duration(minutes: everyMinutes))) {
      if (!t.isBefore(now)) out.add(t);
      if (out.length == count) break;
    }
    return out;
  }

  Map<String, dynamic> toJson(DateTime now) => {
        'hat': code,
        'ad': name,
        'guzergah': route,
        'ilkSefer': _hhmm(first),
        'sonSefer': _hhmm(last),
        'aralikDk': everyMinutes,
        'sonrakiSeferler': nextDepartures(now).map((t) => t.toIso8601String()).toList(),
      };
}

String _hhmm(Duration d) =>
    '${d.inHours.toString().padLeft(2, '0')}:${(d.inMinutes % 60).toString().padLeft(2, '0')}';

String formatClock(Duration d) => _hhmm(d);

class TransitData {
  TransitData({required this.lines, required this.updatedAt});

  final List<BusLine> lines;
  final DateTime updatedAt;
  final bool isSample = true;

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'hatlar': lines.map((l) => l.toJson(DateTime.now())).toList(),
      };
}

const seedBusLines = [
  BusLine(
    code: '1',
    name: 'Üniversite – Merkez',
    route: 'Kampüs, Hastane, Hükümet Konağı, Merkez',
    first: Duration(hours: 6, minutes: 30),
    last: Duration(hours: 23),
    everyMinutes: 15,
  ),
  BusLine(
    code: '3',
    name: 'Otogar – Merkez',
    route: 'Otogar, Ergenekon, Kızılay, Merkez',
    first: Duration(hours: 6),
    last: Duration(hours: 22, minutes: 30),
    everyMinutes: 20,
  ),
  BusLine(
    code: '7',
    name: 'Fatih – Sanayi',
    route: 'Fatih, Merkez, Akyazı, Sanayi Sitesi',
    first: Duration(hours: 7),
    last: Duration(hours: 21),
    everyMinutes: 30,
  ),
];

/// Asistan aracı: `getTransit`.
Future<TransitData> getTransit({bool forceRefresh = false}) async =>
    TransitData(lines: seedBusLines, updatedAt: DateTime.now());
