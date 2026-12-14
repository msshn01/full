import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api_client.dart';
import 'assistant_models.dart';
import 'sse.dart';

/// Akışlı cevabı açan fonksiyon (testte sahtesi verilir).
typedef ChatStreamer = Stream<SseEvent> Function(Map<String, dynamic> body);

/// Sohbet durumu. Geçmişi uygulama tutar, her istekte son mesajlar sunucuya gider.
///
/// Cevap önce akışlı uçtan (`/api/assistant/chat/stream`) istenir ve harf harf ekrana yazılır.
/// Akış hiç metin gelmeden bozulursa normal uca (`/api/assistant/chat`) düşülür; asistan asla boş kalmaz.
class AssistantController extends ChangeNotifier {
  AssistantController({
    ApiClient? client,
    ChatStreamer? streamer,
    this.useStreaming = true,
    this.typingTick = const Duration(milliseconds: 16),
  }) : _client = client ?? ApiClient.instance {
    _streamer = streamer ?? (body) => postSse(_client, '/api/assistant/chat/stream', body);
  }

  final ApiClient _client;
  late final ChatStreamer _streamer;
  final bool useStreaming;
  final Duration typingTick;
  static const _maxHistory = 10;

  final List<ChatMessage> messages = [];
  bool loading = false;

  /// Seçilebilir modeller (sunucu söyler). Boşsa seçici gösterilmez, sunucunun varsayılanı kullanılır.
  List<ModelOption> models = const [];

  /// Kullanıcının seçtiği model ("gemini" | "ollama"); null ise sunucunun varsayılanı.
  String? provider;
  static const _providerKey = 'assistant_provider';

  ModelOption? get selectedModel {
    for (final m in models) {
      if (m.id == provider) return m;
    }
    return null;
  }

  /// Model listesini ve kayıtlı seçimi yükler. Hata olursa seçici gizli kalır, sohbet yine çalışır.
  Future<void> loadModels() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_providerKey);
      final json = await _client.get('/api/assistant/models') as Map<String, dynamic>;
      models = ((json['providers'] as List?) ?? [])
          .map((e) => ModelOption.fromJson(e as Map<String, dynamic>))
          .toList();
      final ids = models.map((m) => m.id).toSet();
      provider = ids.contains(saved) ? saved : json['defaultProvider'] as String?;
      notifyListeners();
    } catch (e) {
      debugPrint('Model listesi alınamadı: $e');
    }
  }

  Future<void> selectModel(String id) async {
    if (provider == id) return;
    provider = id;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_providerKey, id);
    } catch (_) {/* kaydedilemezse bu oturumda yine geçerli */}
  }

  /// Şu an ekrana yazılmakta olan cevap (boşsa "yazıyor..." balonu gösterilir).
  String streamingText = '';
  String _target = '';
  Timer? _typer;
  Completer<void>? _typed;

  Future<void> send(String text, {double? lat, double? lng}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || loading) return;

    messages.add(ChatMessage(role: 'user', content: trimmed));
    loading = true;
    streamingText = '';
    _target = '';
    notifyListeners();

    final history = messages.length > _maxHistory ? messages.sublist(messages.length - _maxHistory) : messages;
    final body = <String, dynamic>{
      'messages': history.map((m) => m.toJson()).toList(),
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (provider != null) 'provider': provider,
    };

    ChatMessage? answer;
    if (useStreaming) answer = await _tryStream(body);
    answer ??= await _plain(body);

    await _finishTyping();
    messages.add(answer);
    loading = false;
    streamingText = '';
    _target = '';
    notifyListeners();
  }

  /// null: akış hiç metin vermeden bozuldu, normal uca düşülsün.
  Future<ChatMessage?> _tryStream(Map<String, dynamic> body) async {
    try {
      await for (final e in _streamer(body)) {
        if (e.event == 'delta') {
          final t = e.json['text'] as String? ?? '';
          if (t.isNotEmpty) _reveal(_target + t);
        } else if (e.event == 'done') {
          final reply = ChatReply.fromJson(e.json);
          _reveal(reply.reply); // yedek cevap delta'sız gelir; son metin her zaman bu
          return reply.toMessage();
        }
      }
    } catch (e) {
      debugPrint('Akışlı asistan hatası: $e');
    }
    if (_target.isEmpty) return null;
    // Metnin bir kısmı geldi ama cevap tamamlanmadı: kullanıcının gördüğünü silmeyiz.
    const note = '\n\n(Bağlantı kesildi, cevap yarım kalmış olabilir. Lütfen tekrar sorun.)';
    _reveal(_target + note);
    return ChatMessage(role: 'assistant', content: _target, fallback: true);
  }

  Future<ChatMessage> _plain(Map<String, dynamic> body) async {
    try {
      final json = await _client.post('/api/assistant/chat', body) as Map<String, dynamic>;
      return ChatReply.fromJson(json).toMessage();
    } catch (e) {
      debugPrint('Asistan hatası: $e');
      return const ChatMessage(
        role: 'assistant',
        content: 'Sunucuya ulaşılamadı. İnternet bağlantınızı kontrol edip tekrar deneyin. '
            'Acil durumlarda 112\'yi arayın.',
        fallback: true,
      );
    }
  }

  // ------------------------------------------------------------ yazma efekti

  /// Hedef metni değiştirir; ekrandaki metin ona doğru birkaç karakter birkaç karakter ilerler.
  void _reveal(String target) {
    _target = target;
    if (!target.startsWith(streamingText)) streamingText = ''; // metin değiştiyse baştan yaz
    _typer ??= Timer.periodic(typingTick, (_) => _tick());
  }

  void _tick() {
    final remaining = _target.length - streamingText.length;
    if (remaining <= 0) {
      _typer?.cancel();
      _typer = null;
      _typed?.complete();
      _typed = null;
      return;
    }
    // Uzun metin geride kalmasın: kalan kısmın 1/12'si, en az 2 karakter.
    final step = math.max(2, (remaining / 12).ceil());
    streamingText = _target.substring(0, math.min(_target.length, streamingText.length + step));
    notifyListeners();
  }

  /// Yazma efekti bitene kadar bekler (en fazla 3 sn; sonra metin tamamen gösterilir).
  Future<void> _finishTyping() async {
    if (_typer == null) return;
    _typed ??= Completer<void>();
    await _typed!.future.timeout(const Duration(seconds: 3), onTimeout: () {});
    _typer?.cancel();
    _typer = null;
    _typed = null;
  }

  void clear() {
    messages.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _typer?.cancel();
    super.dispose();
  }
}
