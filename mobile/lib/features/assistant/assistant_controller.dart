import 'package:flutter/foundation.dart';

import '../../core/server/api_client.dart';
import 'assistant_models.dart';
import 'assistant_repository.dart';

/// Sohbetin durumu: mesajlar ve "yazıyor…" bilgisi. Ekrandan bağımsızdır.
class AssistantController extends ChangeNotifier {
  AssistantController(this._repository);

  final AssistantRepository _repository;

  /// Sunucuya en fazla bu kadar son mesaj gider (istek küçük kalsın).
  static const maxHistory = 12;

  final List<ChatMessage> _messages = [];
  bool _loading = false;
  bool _disposed = false;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get loading => _loading;

  /// Sunucuya ulaşılamazsa gösterilen yedek cevap (112 butonuyla).
  static const offlineReply = ChatMessage(
    fromUser: false,
    text:
        'Şu an şehir sunucusuna ulaşamıyorum. İnternet bağlantınızı kontrol edip tekrar deneyin. '
        'Ana sayfadaki kartlarda güncel hava, yol ve eczane bilgisi var. '
        'Acil bir durumdaysanız hemen 112\'yi arayın.',
    actions: [
      ChatAction(
        type: 'CALL',
        label: '112\'yi ara',
        payload: {'number': '112'},
      ),
      ChatAction(
        type: 'NAVIGATE',
        label: 'Ana sayfaya git',
        payload: {'screen': 'DAILY'},
      ),
    ],
    fallback: true,
  );

  Future<void> send(String text) async {
    final question = text.trim();
    if (question.isEmpty || _loading) return;
    _messages.add(ChatMessage(fromUser: true, text: question));
    _loading = true;
    _notify();

    final history = _messages.length > maxHistory
        ? _messages.sublist(_messages.length - maxHistory)
        : List.of(_messages);
    try {
      _messages.add(await _repository.ask(history));
    } on ApiException {
      _messages.add(offlineReply);
    } catch (_) {
      _messages.add(offlineReply);
    } finally {
      _loading = false;
      _notify();
    }
  }

  void clear() {
    if (_loading) return;
    _messages.clear();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
