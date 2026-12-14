import '../../core/location/location_service.dart';
import '../../core/server/api_client.dart';
import 'assistant_models.dart';

/// Asistanın cevabı nereden aldığını soyutlar. Ekran yalnızca bu arayüzü bilir;
/// testlerde sahte bir uygulaması verilebilir.
abstract interface class AssistantRepository {
  /// [history]: konuşmanın tamamı, son mesaj kullanıcının yeni sorusu.
  /// Sunucuya ulaşılamazsa [ApiException] fırlatır.
  Future<ChatMessage> ask(List<ChatMessage> history);
}

/// Spring sunucusu: `POST /api/assistant/chat`. Sunucu oturum tutmaz; geçmiş her istekte gider.
///
/// Konum biliniyorsa `lat`/`lng` de gider: asistan en yakın toplanma alanını, eczaneyi
/// mesafeye göre sıralar. Konum yoksa soru yine gönderilir.
class ServerAssistantRepository implements AssistantRepository {
  const ServerAssistantRepository(this.api, {this.location});

  final ApiClient api;
  final LocationProvider? location;

  @override
  Future<ChatMessage> ask(List<ChatMessage> history) async {
    final here = await location?.current(timeout: const Duration(seconds: 4));
    final json = await api.post(
      '/api/assistant/chat',
      {
        'messages': [for (final m in history) m.toHistoryJson()],
        if (here != null) 'lat': here.lat,
        if (here != null) 'lng': here.lng,
      },
      // Yapay zekâ cevabı birkaç saniye sürebilir.
      timeout: const Duration(seconds: 30),
    );
    if (json is! Map<String, dynamic>) {
      throw ApiException('Beklenmeyen asistan cevabı');
    }
    final reply = ChatMessage.fromReply(json);
    if (reply.text.isEmpty) throw ApiException('Asistan boş cevap verdi');
    return reply;
  }
}
