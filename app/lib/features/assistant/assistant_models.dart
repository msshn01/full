/// POST /api/assistant/chat modelleri (Spring: assistant/dto/ChatDtos.java ile aynı).
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.content,
    this.sources = const [],
    this.actions = const [],
    this.fallback = false,
    this.provider,
  });

  final String role; // "user" | "assistant"
  final String content;
  final List<ChatSource> sources;
  final List<ChatAction> actions;
  final bool fallback;

  /// Cevabı veren model: "gemini" | "ollama" (yedek cevapta null).
  final String? provider;

  bool get isUser => role == 'user';

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

class ChatSource {
  const ChatSource({required this.title, this.url, this.updatedAt});

  final String title;
  final String? url;
  final String? updatedAt;

  factory ChatSource.fromJson(Map<String, dynamic> j) =>
      ChatSource(title: j['title'] as String, url: j['url'] as String?, updatedAt: j['updatedAt'] as String?);
}

/// type: CALL | SHOW_ASSEMBLY_POINTS | CREATE_REPORT_DRAFT | OPEN_MAP
class ChatAction {
  const ChatAction({required this.type, required this.label, this.payload = const {}});

  final String type;
  final String label;
  final Map<String, dynamic> payload;

  factory ChatAction.fromJson(Map<String, dynamic> j) => ChatAction(
        type: j['type'] as String,
        label: j['label'] as String,
        payload: (j['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

class ChatReply {
  const ChatReply({
    required this.reply,
    required this.sources,
    required this.actions,
    required this.mode,
    required this.fallback,
    this.provider,
  });

  final String reply;
  final List<ChatSource> sources;
  final List<ChatAction> actions;
  final String mode;
  final bool fallback;
  final String? provider;

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
        reply: j['reply'] as String,
        sources: ((j['sources'] as List?) ?? []).map((e) => ChatSource.fromJson(e as Map<String, dynamic>)).toList(),
        actions: ((j['actions'] as List?) ?? []).map((e) => ChatAction.fromJson(e as Map<String, dynamic>)).toList(),
        mode: j['mode'] as String? ?? 'NORMAL',
        fallback: j['fallback'] as bool? ?? false,
        provider: j['provider'] as String?,
      );

  ChatMessage toMessage() => ChatMessage(
      role: 'assistant', content: reply, sources: sources, actions: actions, fallback: fallback, provider: provider);
}

/// GET /api/assistant/models: kullanıcının seçebileceği dil modeli (Gemini bulut / Ollama yerel).
class ModelOption {
  const ModelOption({required this.id, required this.label, this.model, this.local = false, this.available = true, this.note});

  final String id; // "gemini" | "ollama"
  final String label;
  final String? model;
  final bool local;
  final bool available;
  final String? note; // available=false ise nedeni

  factory ModelOption.fromJson(Map<String, dynamic> j) => ModelOption(
        id: j['id'] as String,
        label: j['label'] as String? ?? j['id'] as String,
        model: j['model'] as String?,
        local: j['local'] as bool? ?? false,
        available: j['available'] as bool? ?? true,
        note: j['note'] as String?,
      );
}
