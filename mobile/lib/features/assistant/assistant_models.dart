// Asistan sohbetinin veri tipleri (`POST /api/assistant/chat`, sunucu tarafı Temel'in).

/// Cevaptaki buton. type: NAVIGATE | CALL | OPEN_URL
class ChatAction {
  const ChatAction({
    required this.type,
    required this.label,
    this.payload = const {},
  });

  final String type;
  final String label;
  final Map<String, dynamic> payload;

  factory ChatAction.fromJson(Map<String, dynamic> m) => ChatAction(
    type: '${m['type'] ?? ''}'.toUpperCase(),
    label: '${m['label'] ?? ''}',
    payload: m['payload'] is Map
        ? Map<String, dynamic>.from(m['payload'] as Map)
        : const {},
  );
}

/// Cevabın dayandığı kaynak (hava servisi, AFAD rehberi…).
class ChatSource {
  const ChatSource({required this.title, this.url});

  final String title;
  final String? url;

  factory ChatSource.fromJson(Map<String, dynamic> m) => ChatSource(
    title: '${m['title'] ?? ''}',
    url: m['url'] is String ? m['url'] as String : null,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.fromUser,
    required this.text,
    this.sources = const [],
    this.actions = const [],
    this.fallback = false,
  });

  final bool fromUser;
  final String text;
  final List<ChatSource> sources;
  final List<ChatAction> actions;

  /// true: cevap yapay zekâdan değil yedek metinden geldi.
  final bool fallback;

  /// Sunucuya giden geçmiş biçimi: `{ role, content }`.
  Map<String, String> toHistoryJson() => {
    'role': fromUser ? 'user' : 'assistant',
    'content': text,
  };

  factory ChatMessage.fromReply(Map<String, dynamic> m) => ChatMessage(
    fromUser: false,
    text: '${m['reply'] ?? ''}'.trim(),
    sources: [
      for (final s in (m['sources'] as List? ?? const []))
        if (s is Map<String, dynamic>) ChatSource.fromJson(s),
    ],
    actions: [
      for (final a in (m['actions'] as List? ?? const []))
        if (a is Map<String, dynamic>) ChatAction.fromJson(a),
    ],
    fallback: m['fallback'] == true,
  );
}
