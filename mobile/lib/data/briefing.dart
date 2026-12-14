import '../core/server/api_client.dart';

/// "Günün özeti" kartı: `GET /api/daily/briefing` (sunucu tarafı Temel'in).
/// Sunucu özetin metnini ya yapay zekâyla (LLM) ya da kurallarla (RULES) üretir.
class Briefing {
  Briefing({
    required this.greeting,
    required this.summary,
    required this.highlights,
    required this.byAi,
  });

  final String greeting;
  final String summary;

  /// Özetteki maddeler: (tür, metin). Tür: WEATHER, ROAD, OUTAGE, ANNOUNCEMENT, EARTHQUAKE…
  final List<(String kind, String text)> highlights;

  /// true: özeti yapay zekâ yazdı; false: kural tabanlı yedek.
  final bool byAi;

  factory Briefing.fromJson(Map<String, dynamic> m) => Briefing(
    greeting: '${m['greeting'] ?? 'Merhaba'}',
    summary: '${m['summary'] ?? ''}',
    highlights: [
      for (final h in (m['highlights'] as List? ?? const []))
        if (h is Map) ('${h['kind'] ?? ''}', '${h['text'] ?? ''}'),
    ],
    byAi: '${m['source']}'.toUpperCase() == 'LLM',
  );
}

abstract interface class BriefingSource {
  /// Özet yoksa ya da sunucuya ulaşılamazsa null (kart gizlenir).
  Future<Briefing?> fetch();
}

class NoBriefingSource implements BriefingSource {
  const NoBriefingSource();

  @override
  Future<Briefing?> fetch() async => null;
}

class ServerBriefingSource implements BriefingSource {
  const ServerBriefingSource(this.api);

  final ApiClient api;

  @override
  Future<Briefing?> fetch() async {
    try {
      final json = await api.get(
        '/api/daily/briefing',
        timeout: const Duration(seconds: 12),
      );
      if (json is! Map<String, dynamic>) return null;
      final b = Briefing.fromJson(json);
      return b.summary.trim().isEmpty ? null : b;
    } on ApiException {
      return null;
    }
  }
}

/// Varsayılan: özet yok. `main.dart` sunucuyu bağlar.
BriefingSource briefingSource = const NoBriefingSource();

Future<Briefing?> getBriefing() => briefingSource.fetch();
