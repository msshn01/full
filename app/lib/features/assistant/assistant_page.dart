import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_navigator.dart';
import '../../core/city_mode_service.dart';
import '../../core/location_service.dart';
import 'assistant_controller.dart';
import 'assistant_models.dart';

/// LLM şehir asistanı sohbet ekranı (sahibi: Temel).
class AssistantPage extends StatelessWidget {
  const AssistantPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AssistantController()..loadModels(),
      child: const _AssistantView(),
    );
  }
}

class _AssistantView extends StatefulWidget {
  const _AssistantView();

  @override
  State<_AssistantView> createState() => _AssistantViewState();
}

class _AssistantViewState extends State<_AssistantView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  static const _normalSuggestions = [
    'Bugün hava nasıl, buzlanma var mı?',
    'Mahallemde su kesintisi var mı?',
    'Sokağımızdaki lamba yanmıyor',
    'Nöbetçi eczane hangisi?',
  ];

  static const _crisisSuggestions = [
    'En yakın toplanma alanı nerede?',
    'Enkaz altında biri var, ne yapmalıyım?',
    'Deprem sırasında ne yapmalıyım?',
    'Su ve battaniye nereden bulabilirim?',
  ];

  @override
  void initState() {
    super.initState();
    // İzin penceresi ilk mesajda değil, ekran açılınca çıksın; konum önbelleğe alınır.
    LocationService.current();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    _input.clear();
    final controller = context.read<AssistantController>();
    // Konum yoksa (izin verilmedi vb.) asistan yine çalışır, sadece mesafe bilgisi olmaz.
    final location = await LocationService.current();
    await controller.send(text, lat: location?.lat, lng: location?.lng);
    if (_scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent + 200,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AssistantController>();
    final isCrisis = context.watch<CityModeService>().isCrisis;
    final suggestions = isCrisis ? _crisisSuggestions : _normalSuggestions;

    // Cevap yazılırken son satır görünür kalsın.
    if (controller.loading && controller.streamingText.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    }

    return Column(
      children: [
        if (controller.models.isNotEmpty) _ModelSelector(controller: controller),
        Expanded(
          child: controller.messages.isEmpty
              ? _EmptyState(isCrisis: isCrisis, suggestions: suggestions, onTap: _send)
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: controller.messages.length + (controller.loading ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == controller.messages.length) {
                      // Cevap akarken yazılan metin, akış başlamadan "yazıyor..." balonu
                      if (controller.streamingText.isEmpty) return const _TypingBubble();
                      return _MessageBubble(
                          message: ChatMessage(role: 'assistant', content: controller.streamingText));
                    }
                    return _MessageBubble(message: controller.messages[i]);
                  },
                ),
        ),
        if (controller.messages.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final s in suggestions)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ActionChip(label: Text(s), onPressed: controller.loading ? null : () => _send(s)),
                  ),
              ],
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: isCrisis ? 'Durumunuzu yazın...' : 'Şehirle ilgili bir şey sorun...',
                      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  icon: const Icon(Icons.send),
                  onPressed: controller.loading ? null : () => _send(_input.text),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Model seçici: Gemini (bulut) ya da yerel model (Ollama, veri laptoptan çıkmaz).
class _ModelSelector extends StatelessWidget {
  const _ModelSelector({required this.controller});

  final AssistantController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = controller.selectedModel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          Text('Model:', style: TextStyle(color: scheme.onSurfaceVariant)),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final m in controller.models)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Tooltip(
                        message: !m.available
                            ? (m.note ?? 'Şu an kullanılamıyor')
                            : m.local
                                ? 'Bilgisayarda çalışır, veri dışarı çıkmaz (KVKK)'
                                : 'Google Gemini (bulut)',
                        child: ChoiceChip(
                          avatar: Icon(m.local ? Icons.lock_outline : Icons.cloud_outlined, size: 16),
                          label: Text(m.local ? 'Yerel model' : 'Gemini'),
                          selected: controller.provider == m.id,
                          onSelected: controller.loading || !m.available ? null : (_) => controller.selectModel(m.id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (selected?.model != null)
            Text(selected!.model!, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isCrisis, required this.suggestions, required this.onTap});

  final bool isCrisis;
  final List<String> suggestions;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(isCrisis ? Icons.health_and_safety : Icons.assistant, size: 56, color: theme.colorScheme.primary),
        const SizedBox(height: 12),
        Text(isCrisis ? 'Kriz Rehberi' : 'Şehir Asistanı',
            textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          isCrisis
              ? 'Ne yapmanız gerektiğini adım adım söyleyeyim.'
              : 'Hava, yollar, kesintiler, duyurular ve ihbarlar hakkında sorun.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        for (final s in suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(onPressed: () => onTap(s), child: Text(s)),
          ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(message.content, style: TextStyle(color: isUser ? scheme.onPrimary : scheme.onSurface)),
            if (message.sources.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final s in message.sources)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.source, size: 16),
                      label: Text(s.updatedAt == null ? s.title : '${s.title} · ${s.updatedAt}',
                          style: const TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ],
            if (message.actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [for (final a in message.actions) _ActionButton(action: a)],
              ),
            ],
            if (!isUser && message.provider != null) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(message.provider == 'ollama' ? Icons.lock_outline : Icons.cloud_outlined,
                      size: 13, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(message.provider == 'ollama' ? 'Yerel model' : 'Gemini',
                      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action});

  final ChatAction action;

  Future<void> _run(BuildContext context) async {
    switch (action.type) {
      case 'CALL':
        await launchUrl(Uri(scheme: 'tel', path: action.payload['number']?.toString() ?? '112'));
      case 'OPEN_URL':
        final url = Uri.tryParse(action.payload['url']?.toString() ?? '');
        if (url != null) await launchUrl(url, mode: LaunchMode.externalApplication);
      case 'NAVIGATE':
        final request = NavigationRequest.fromPayload(action.payload);
        if (request != null) {
          context.read<AppNavigator>().go(request);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${action.label}: ekran bulunamadı')));
        }
      default:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${action.label}: desteklenmiyor')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCall = action.type == 'CALL';
    return FilledButton.icon(
      style: isCall ? FilledButton.styleFrom(backgroundColor: Colors.red) : null,
      icon: Icon(
          isCall
              ? Icons.call
              : action.type == 'OPEN_URL'
                  ? Icons.open_in_new
                  : Icons.arrow_forward,
          size: 18),
      label: Text(action.label),
      onPressed: () => _run(context),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 10),
            Text('Yazıyor...'),
          ],
        ),
      ),
    );
  }
}
