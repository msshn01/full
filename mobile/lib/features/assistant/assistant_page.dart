import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/app_navigator.dart';
import '../../core/services.dart';
import '../../utils/launch.dart';
import 'assistant_controller.dart';
import 'assistant_models.dart';
import 'assistant_repository.dart';

/// Asistan sekmesi: şehirle ilgili soruları sunucudaki yapay zekâya sorar.
/// Cevaptaki butonlar (arama, ilgili ekrana gitme, web sayfası) dokunulabilir.
class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, this.repository});

  /// Testler için. Verilmezse sunucu kullanılır.
  final AssistantRepository? repository;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  static const _suggestions = [
    'Bugün hava nasıl, buzlanma var mı?',
    'Nöbetçi eczane hangisi?',
    'Deprem olursa ne yapmalıyım?',
    'Yollarda kapalı geçit var mı?',
  ];

  AssistantController? _controller;
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Bir kez kurulur; didChangeDependencies birçok kez çağrılabilir.
    if (_controller == null) {
      _controller = AssistantController(
        widget.repository ??
            ServerAssistantRepository(
              ServicesScope.of(context).api,
              location: ServicesScope.of(context).location,
            ),
      );
      _controller!.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onChanged);
    _controller?.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    // Yeni mesaja kaydır.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _send([String? text]) {
    final value = text ?? _input.text;
    if (value.trim().isEmpty) return;
    _input.clear();
    _controller!.send(value);
  }

  void _runAction(ChatAction action) {
    final p = action.payload;
    switch (action.type) {
      case 'CALL':
        final number = '${p['number'] ?? ''}';
        if (number.isNotEmpty) callNumber(context, number);
      case 'OPEN_URL':
        final url = '${p['url'] ?? ''}';
        if (url.startsWith('https://') || url.startsWith('http://')) {
          openWeb(context, url);
        }
      case 'NAVIGATE':
        final nav = ServicesScope.of(context).navigator;
        switch ('${p['screen'] ?? ''}'.toUpperCase()) {
          case 'REPORT_FORM':
            final prefill = p['prefill'];
            nav.open(
              AppTab.report,
              prefill: prefill is Map
                  ? Map<String, dynamic>.from(prefill)
                  : const <String, dynamic>{},
            );
          case 'MY_REPORTS':
            nav.open(AppTab.report);
          case 'ASSEMBLY_POINTS':
            nav.open(AppTab.emergency, section: 'assembly_points');
          case 'EMERGENCY':
            nav.open(AppTab.emergency);
          default:
            final section = p['section'];
            nav.open(AppTab.home, section: section is String ? section : null);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final messages = controller.messages;
    return Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? _EmptyState(suggestions: _suggestions, onPick: _send)
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  itemCount: messages.length + (controller.loading ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == messages.length) return const _TypingBubble();
                    return _MessageBubble(
                      message: messages[i],
                      onAction: _runAction,
                    );
                  },
                ),
        ),
        _InputBar(
          controller: _input,
          enabled: !controller.loading,
          onSend: _send,
          onClear: messages.isEmpty || controller.loading
              ? null
              : controller.clear,
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.suggestions, required this.onPick});

  final List<String> suggestions;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.alpineTeal, AppColors.brand],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 34,
              ),
              const SizedBox(height: 12),
              Text(
                'Erzincan Şehir Asistanı',
                style: text.headlineSmall?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                'Erzincan hakkında sorun: hava, yollar, eczaneler, duyurular ve deprem anında ne yapmalı. '
                'Cevaplar şehrin güncel verisinden gelir.',
                style: text.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Örnek sorular', style: text.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        for (final s in suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(AppSpacing.minTouch),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onPressed: () => onPick(s),
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              label: Text(s, textAlign: TextAlign.start),
            ),
          ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.onAction});

  final ChatMessage message;
  final ValueChanged<ChatAction> onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final mine = message.fromUser;
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: mine ? AppColors.brand : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(mine ? 18 : 4),
          bottomRight: Radius.circular(mine ? 4 : 18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText.rich(
            TextSpan(children: replySpans(message.text)),
            style: text.bodyLarge?.copyWith(color: mine ? Colors.white : null),
          ),
          if (message.sources.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Kaynak: ${message.sources.map((s) => s.title).where((t) => t.isNotEmpty).join(', ')}',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          if (message.fallback && !mine) ...[
            const SizedBox(height: 6),
            Text(
              'Yedek cevap',
              style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Semantics(
            label: mine ? 'Sizin sorunuz' : 'Asistanın cevabı',
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.86,
              ),
              child: bubble,
            ),
          ),
          if (message.actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in message.actions)
                    FilledButton.tonalIcon(
                      onPressed: () => onAction(a),
                      icon: Icon(switch (a.type) {
                        'CALL' => Icons.call_rounded,
                        'OPEN_URL' => Icons.open_in_new_rounded,
                        _ => Icons.arrow_forward_rounded,
                      }),
                      label: Text(a.label.isEmpty ? 'Aç' : a.label),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        liveRegion: true,
        label: 'Asistan cevap yazıyor',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 10),
              Flexible(child: Text('Yazıyor…', style: text.bodyMedium)),
            ],
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.onSend,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onSend;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (onClear != null)
              IconButton(
                tooltip: 'Sohbeti temizle',
                onPressed: onClear,
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
            Expanded(
              child: TextField(
                controller: controller,
                enabled: enabled,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: enabled ? onSend : null,
                decoration: InputDecoration(
                  hintText: 'Sorunuzu yazın…',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton.filled(
              tooltip: 'Gönder',
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouch,
                minHeight: AppSpacing.minTouch,
              ),
              onPressed: enabled ? () => onSend(controller.text) : null,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yapay zekâ cevabındaki basit Markdown'ı gösterir: `**kalın**` kalın yazılır,
/// satır başındaki `- ` / `* ` madde işaretine (•) çevrilir. Diğer her şey düz metindir.
List<TextSpan> replySpans(String raw) {
  final text = raw.replaceAllMapped(
    RegExp(r'^(\s*)[-*] ', multiLine: true),
    (m) => '${m[1]}• ',
  );
  final spans = <TextSpan>[];
  var bold = false;
  for (final part in text.split('**')) {
    if (part.isNotEmpty) {
      spans.add(
        TextSpan(
          text: part,
          style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
      );
    }
    bold = !bold;
  }
  return spans;
}
