import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/data/announcements.dart';
import 'package:sehir_asistan/data/events.dart';
import 'package:sehir_asistan/data/prayer_times.dart';

void main() {
  group('Namaz vakitleri', () {
    final day = DateTime(2026, 12, 14);
    PrayerTimesData data() => PrayerTimesData(updatedAt: day, times: [
          PrayerTime('İmsak', day.add(const Duration(hours: 5, minutes: 58))),
          PrayerTime('Öğle', day.add(const Duration(hours: 12, minutes: 22))),
          PrayerTime('Yatsı', day.add(const Duration(hours: 18, minutes: 30))),
        ]);

    test('Sıradaki vakit doğru bulunur', () {
      expect(data().next(day.add(const Duration(hours: 12))).name, 'Öğle');
    });

    test('Yatsıdan sonra sıradaki yarının imsakıdır', () {
      final n = data().next(day.add(const Duration(hours: 23)));
      expect(n.name, 'İmsak');
      expect(n.time.day, 15);
    });
  });

  test('Duyurular: acil en üstte, Firestore biçimi okunur', () async {
    final a = Announcement.fromMap('x', {
      'title': 'Deprem',
      'body': 'Toplanma alanlarına gidin',
      'level': 'acil',
      'createdAt': '2026-12-14T10:00:00',
    });
    expect(a.level, AnnouncementLevel.acil);
    expect(a.createdAt, DateTime(2026, 12, 14, 10));

    final d = await getAnnouncements();
    expect(d.items.first.level.index >= d.items.last.level.index, isTrue);
  });

  test('Pazarlar haftanın gününe göre seçilir', () {
    final e = seedEvents(DateTime(2026, 12, 15)); // Salı
    expect(e.marketsOn(DateTime(2026, 12, 15)).map((m) => m.name), contains('Salı Pazarı'));
  });
}
