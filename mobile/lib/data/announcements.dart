/// Belediye / AFAD duyuruları.
/// Alanlar veri sözleşmesindeki `announcements/{id}` ile aynıdır:
///   { title, body, level: "info" | "uyari" | "acil", createdAt }
/// Firebase kurulana kadar ÖRNEK VERİ döner; sonra Firestore'dan okunacak
/// (panel — Temel — bu koleksiyona yazar).
enum AnnouncementLevel { info, uyari, acil }

class Announcement {
  Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.level,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final AnnouncementLevel level;
  final DateTime createdAt;

  /// Firestore belgesinden (createdAt: Timestamp ya da ISO metin).
  factory Announcement.fromMap(String id, Map<String, dynamic> m) => Announcement(
        id: id,
        title: '${m['title'] ?? ''}',
        body: '${m['body'] ?? ''}',
        level: AnnouncementLevel.values.firstWhere(
          (l) => l.name == m['level'],
          orElse: () => AnnouncementLevel.info,
        ),
        createdAt: _parseCreated(m['createdAt']),
      );

  static DateTime _parseCreated(Object? c) {
    if (c is DateTime) return c;
    if (c is String) return DateTime.tryParse(c) ?? DateTime.now();
    try {
      return (c as dynamic).toDate() as DateTime; // Firestore Timestamp
    } catch (_) {
      return DateTime.now();
    }
  }

  Map<String, dynamic> toJson() => {
        'baslik': title,
        'metin': body,
        'seviye': level.name,
        'zaman': createdAt.toIso8601String(),
      };
}

class AnnouncementsData {
  AnnouncementsData({required this.items, required this.updatedAt, this.isSample = false});

  /// Önce acil, sonra uyarı, sonra bilgi; her grupta yeniden eskiye.
  final List<Announcement> items;
  final DateTime updatedAt;
  final bool isSample;

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'duyurular': items.map((a) => a.toJson()).toList(),
      };
}

List<Announcement> seedAnnouncements(DateTime now) => [
      Announcement(
        id: 'seed-1',
        title: 'Kar ve buzlanma uyarısı',
        body: 'Belediye ekipleri ana caddelerde tuzlama yapıyor. Zorunlu olmadıkça araçla yola çıkmayın.',
        level: AnnouncementLevel.uyari,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      Announcement(
        id: 'seed-2',
        title: 'Kış dönemi sosyal yardım başvuruları',
        body: 'Yakacak ve gıda yardımı başvuruları belediye sosyal yardım biriminde alınıyor.',
        level: AnnouncementLevel.info,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];

/// Asistan aracı: `getAnnouncements`.
Future<AnnouncementsData> getAnnouncements({bool forceRefresh = false}) async {
  final now = DateTime.now();
  final items = seedAnnouncements(now)
    ..sort((a, b) {
      final byLevel = b.level.index.compareTo(a.level.index);
      return byLevel != 0 ? byLevel : b.createdAt.compareTo(a.createdAt);
    });
  return AnnouncementsData(items: items, updatedAt: now, isSample: true);
}
