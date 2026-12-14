/// POST /api/assistant/chat modelleri (Spring: assistant/dto/ChatDtos.java ile aynı).
class ChatMessage {
  const ChatMessage({required this.role, required this.content, this.sources = const [], this.actions = const [], this.fallback = false});

  final String role; // "user" | "assistant"
  final String content;
  final List<ChatSource> sources;
  final List<ChatAction> actions;
  final bool fallback;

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
  const ChatReply({required this.reply, required this.sources, required this.actions, required this.mode, required this.fallback});

  final String reply;
  final List<ChatSource> sources;
  final List<ChatAction> actions;
  final String mode;
  final bool fallback;

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
        reply: j['reply'] as String,
        sources: ((j['sources'] as List?) ?? []).map((e) => ChatSource.fromJson(e as Map<String, dynamic>)).toList(),
        actions: ((j['actions'] as List?) ?? []).map((e) => ChatAction.fromJson(e as Map<String, dynamic>)).toList(),
        mode: j['mode'] as String? ?? 'NORMAL',
        fallback: j['fallback'] as bool? ?? false,
      );

  ChatMessage toMessage() =>
      ChatMessage(role: 'assistant', content: reply, sources: sources, actions: actions, fallback: fallback);
}
