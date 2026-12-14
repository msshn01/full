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
class ServerAssistantRepository implements AssistantRepository {
  const ServerAssistantRepository(this.api);

  final ApiClient api;

  @override
  Future<ChatMessage> ask(List<ChatMessage> history) async {
    final json = await api.post(
      '/api/assistant/chat',
      {
        'messages': [for (final m in history) m.toHistoryJson()],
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
