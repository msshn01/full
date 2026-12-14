import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import 'assistant_models.dart';

/// Sohbet durumu. Geçmişi uygulama tutar, her istekte son mesajlar sunucuya gider.
class AssistantController extends ChangeNotifier {
  AssistantController({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;
  static const _maxHistory = 10;

  final List<ChatMessage> messages = [];
  bool loading = false;

  Future<void> send(String text, {double? lat, double? lng}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || loading) return;

    messages.add(ChatMessage(role: 'user', content: trimmed));
    loading = true;
    notifyListeners();

    try {
      final history = messages.length > _maxHistory ? messages.sublist(messages.length - _maxHistory) : messages;
      final json = await _client.post('/api/assistant/chat', {
        'messages': history.map((m) => m.toJson()).toList(),
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      }) as Map<String, dynamic>;
      messages.add(ChatReply.fromJson(json).toMessage());
    } catch (e) {
      debugPrint('Asistan hatası: $e');
      messages.add(const ChatMessage(
        role: 'assistant',
        content: 'Sunucuya ulaşılamadı. İnternet bağlantınızı kontrol edip tekrar deneyin. '
            'Acil durumlarda 112\'yi arayın.',
        fallback: true,
      ));
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void clear() {
    messages.clear();
    notifyListeners();
  }
}
