/// Etkinlikler ve semt pazarları.
/// Belediyenin açık bir etkinlik API'si olmadığı için ÖRNEK VERİDİR (seed).
class CityEvent {
  CityEvent({required this.title, required this.place, required this.start, this.category = 'Etkinlik'});

  final String title;
  final String place;
  final DateTime start;
  final String category; // Kültür, Spor, Fuar...

  Map<String, dynamic> toJson() => {
        'baslik': title,
        'yer': place,
        'baslangic': start.toIso8601String(),
        'tur': category,
      };
}

/// Haftanın belli günü kurulan semt pazarı.
class Market {
  Market({required this.name, required this.place, required this.weekday, this.hours = '08:00 – 17:00'});

  final String name;
  final String place;
  final int weekday; // DateTime.monday … DateTime.sunday
  final String hours;

  Map<String, dynamic> toJson() => {'ad': name, 'yer': place, 'gun': weekday, 'saat': hours};
}

class EventsData {
  EventsData({required this.events, required this.markets, required this.updatedAt});

  final List<CityEvent> events; // yaklaşanlar, tarihe göre
  final List<Market> markets;
  final DateTime updatedAt;
  final bool isSample = true;

  List<Market> marketsOn(DateTime day) => markets.where((m) => m.weekday == day.weekday).toList();

  Map<String, dynamic> toJson() {
    final now = DateTime.now();
    return {
      'ornekVeri': isSample,
      'etkinlikler': events.map((e) => e.toJson()).toList(),
      'bugunkuPazarlar': marketsOn(now).map((m) => m.toJson()).toList(),
      'tumPazarlar': markets.map((m) => m.toJson()).toList(),
    };
  }
}

/// Tarihler "bugün"e göre üretilir: demo hangi gün yapılırsa yapılsın yaklaşan etkinlik görünür.
EventsData seedEvents(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  return EventsData(
    updatedAt: now,
    events: [
      CityEvent(
        title: 'Halk konseri',
        place: 'Kültür Merkezi',
        start: today.add(const Duration(hours: 20)),
        category: 'Kültür',
      ),
      CityEvent(
        title: 'Ergan Dağı kayak sezonu açılışı',
        place: 'Ergan Dağı Kayak Merkezi',
        start: today.add(const Duration(days: 2, hours: 10)),
        category: 'Spor',
      ),
      CityEvent(
        title: 'Kitap ve kültür fuarı',
        place: 'Fuar alanı',
        start: today.add(const Duration(days: 4, hours: 11)),
        category: 'Fuar',
      ),
    ],
    markets: [
      Market(name: 'Salı Pazarı', place: 'Kızılay Mahallesi', weekday: DateTime.tuesday),
      Market(name: 'Perşembe Pazarı', place: 'Fatih Mahallesi', weekday: DateTime.thursday),
      Market(name: 'Cumartesi Köylü Pazarı', place: 'Hal yanı', weekday: DateTime.saturday),
      Market(name: 'Pazartesi Pazarı', place: 'Ergenekon Mahallesi', weekday: DateTime.monday),
    ],
  );
}

/// Asistan aracı: `getEvents`.
Future<EventsData> getEvents({bool forceRefresh = false}) async {
  final now = DateTime.now();
  final d = seedEvents(now);
  final upcoming = d.events.where((e) => e.start.isAfter(now.subtract(const Duration(hours: 3)))).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  return EventsData(events: upcoming, markets: d.markets, updatedAt: now);
}
