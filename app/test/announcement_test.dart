import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_app/features/panel/announcements/announcement.dart';

void main() {
  test('Duyuru JSON çözülür, bilinmeyen seviye Bilgi olur', () {
    final a = Announcement.fromJson({
      'id': 7,
      'title': 'Su kesintisi',
      'body': 'Fatih Mahallesi 10:00-14:00',
      'level': 'WARNING',
      'createdAt': '2026-12-14T10:00:00Z',
    });
    expect(a.id, 7);
    expect(a.level, AnnouncementLevel.warning);
    expect(a.createdAt, isNotNull);

    final b = Announcement.fromJson({'title': 'x', 'body': 'y', 'level': 'GARIP'});
    expect(b.level, AnnouncementLevel.info);
    expect(b.createdAt, isNull);
  });

  test('Duyuru fotoğrafı: göreli adres sunucu adresiyle birleşir, boş adres yok sayılır', () {
    final a = Announcement.fromJson({
      'id': 1,
      'title': 'Yol çalışması',
      'body': 'Ana cadde kapalı',
      'level': 'INFO',
      'imageUrl': '/api/announcements/images/x.jpg',
    });
    expect(a.imageUrl, '/api/announcements/images/x.jpg');
    expect(a.imageSrc, endsWith('/api/announcements/images/x.jpg'));
    expect(a.imageSrc, startsWith('http'));

    final b = Announcement.fromJson({'title': 'x', 'body': 'y', 'imageUrl': ''});
    expect(b.imageUrl, isNull);
    expect(b.imageSrc, isNull);
  });
}
