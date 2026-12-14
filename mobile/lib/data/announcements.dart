import '../core/server/api_client.dart';

/// Belediye / AFAD duyuruları.
/// Panel (Temel) `POST /api/announcements` ile yayınlar, uygulama `GET /api/announcements`
/// ile okur: `{ id, title, body, level: INFO | WARNING | EMERGENCY, imageUrl, createdAt }`.
/// Sunucuya ulaşılamazsa ÖRNEK VERİ gösterilir (demo çökmez).
enum AnnouncementLevel { info, uyari, acil }

class Announcement {
  Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.level,
    required this.createdAt,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String body;
  final AnnouncementLevel level;
  final DateTime createdAt;

  /// Panelden yüklenen fotoğrafın tam adresi (yoksa null).
  final String? imageUrl;

  /// Sunucu cevabındaki tek duyuru. [resolveUrl] göreli fotoğraf adresini tam adrese çevirir.
  factory Announcement.fromServer(
    Map<String, dynamic> m, {
    String Function(String path)? resolveUrl,
  }) {
    final image = m['imageUrl'];
    return Announcement(
      id: 'srv-${m['id']}',
      title: '${m['title'] ?? ''}',
      body: '${m['body'] ?? ''}',
      level: switch ('${m['level']}'.toUpperCase()) {
        'EMERGENCY' => AnnouncementLevel.acil,
        'WARNING' => AnnouncementLevel.uyari,
        _ => AnnouncementLevel.info,
      },
      createdAt: (DateTime.tryParse('${m['createdAt']}') ?? DateTime.now())
          .toLocal(),
      imageUrl: image is String && image.isNotEmpty
          ? (resolveUrl?.call(image) ?? image)
          : null,
    );
  }

  /// Firestore belgesinden (createdAt: Timestamp ya da ISO metin).
  factory Announcement.fromMap(String id, Map<String, dynamic> m) =>
      Announcement(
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
  AnnouncementsData({
    required this.items,
    required this.updatedAt,
    this.isSample = false,
  });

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

/// Duyuruların nereden geldiğini soyutlar (sunucu, örnek veri…).
/// Ekranlar yalnızca [getAnnouncements] çağırır; kaynağı `main.dart` seçer.
abstract interface class AnnouncementSource {
  Future<AnnouncementsData> fetch();
}

/// Sunucu olmadan: örnek duyurular.
class SeedAnnouncementSource implements AnnouncementSource {
  const SeedAnnouncementSource();

  @override
  Future<AnnouncementsData> fetch() async {
    final now = DateTime.now();
    return AnnouncementsData(
      items: seedAnnouncements(now),
      updatedAt: now,
      isSample: true,
    );
  }
}

/// Spring sunucusu: `GET /api/announcements`. Ulaşılamazsa [ApiException] fırlatır.
class ServerAnnouncementSource implements AnnouncementSource {
  const ServerAnnouncementSource(this.api);

  final ApiClient api;

  @override
  Future<AnnouncementsData> fetch() async {
    final json = await api.get('/api/announcements?limit=20');
    if (json is! List) throw ApiException('Beklenmeyen duyuru cevabı');
    final items = [
      for (final m in json)
        if (m is Map<String, dynamic>)
          Announcement.fromServer(
            m,
            resolveUrl: (path) => api.config.resolve(path).toString(),
          ),
    ];
    return AnnouncementsData(items: items, updatedAt: DateTime.now());
  }
}

/// Önce [primary] denenir; hata verirse [fallback] kullanılır.
class FallbackAnnouncementSource implements AnnouncementSource {
  const FallbackAnnouncementSource(this.primary, this.fallback);

  final AnnouncementSource primary;
  final AnnouncementSource fallback;

  @override
  Future<AnnouncementsData> fetch() async {
    try {
      return await primary.fetch();
    } catch (_) {
      return fallback.fetch();
    }
  }
}

/// Uygulamanın kullandığı kaynak. Varsayılan örnek veri; `main.dart` sunucuyu bağlar.
AnnouncementSource announcementSource = const SeedAnnouncementSource();

/// Asistan aracı: `getAnnouncements`. Önce acil, sonra uyarı, sonra bilgi; her grupta yeniden eskiye.
Future<AnnouncementsData> getAnnouncements({bool forceRefresh = false}) async {
  final data = await announcementSource.fetch();
  final items = [...data.items]
    ..sort((a, b) {
      final byLevel = b.level.index.compareTo(a.level.index);
      return byLevel != 0 ? byLevel : b.createdAt.compareTo(a.createdAt);
    });
  return AnnouncementsData(
    items: items,
    updatedAt: data.updatedAt,
    isSample: data.isSample,
  );
}
