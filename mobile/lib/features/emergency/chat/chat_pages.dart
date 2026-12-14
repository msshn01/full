import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../mesh/mesh_controller.dart';
import '../mesh/mesh_models.dart';
import '../mesh/mesh_protocol.dart';
import '../mesh/mesh_scope.dart';
import '../mesh_widgets.dart';
import 'contact_qr.dart';

/// Kişiler ve sohbetler (internetsiz mesajlaşma, §6).
class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key});

  Future<void> _add(BuildContext context) async {
    final person = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const AddContactPage()));
    if (person != null && context.mounted) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ChatPage(person: person)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final text = Theme.of(context).textTheme;
    final list = mesh.contacts;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mesajlar'),
        actions: [
          IconButton(
            tooltip: 'Kişi kodum',
            icon: const Icon(Icons.qr_code_2_rounded),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const MyCodePage())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Kişi ekle'),
      ),
      body: list.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                const Icon(
                  Icons.forum_rounded,
                  size: 64,
                  color: AppColors.alpineTeal,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Henüz kişi yok',
                  textAlign: TextAlign.center,
                  style: text.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Yakınlarınla QR kodlarınızı birbirinize okutun. Deprem anında internet olmasa da '
                  'kartlar üzerinden mesajlaşabilirsiniz.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final c = list[i];
                final msgs = mesh.messages(c.person);
                final last = msgs.isEmpty ? null : msgs.last;
                final unread = mesh.unread(c.person);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.alpineTeal.withValues(
                      alpha: 0.15,
                    ),
                    child: Text(
                      displayName(c.name).characters.first.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.alpineTeal,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  title: Text(c.name == '-' ? c.person : displayName(c.name)),
                  subtitle: Text(
                    last == null ? c.person : _preview(last),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: unread > 0
                      ? Badge(
                          label: Text('$unread'),
                          backgroundColor: AppColors.crisis,
                        )
                      : null,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatPage(person: c.person),
                    ),
                  ),
                );
              },
            ),
    );
  }

  static String _preview(ChatMessage m) {
    final q = quickMessages[m.quick];
    final body = [?q, if (m.text.isNotEmpty) m.text].join(' · ');
    return m.mine ? 'Sen: $body' : body;
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.person});
  final String person;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _text = TextEditingController();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final mesh = MeshScope.read(context);
      mesh.openChat = widget.person;
      mesh.markRead(widget.person);
      unawaited(mesh.queryTokens());
    });
    // Jeton geri sayımı ekranda aksın.
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  MeshController? _mesh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mesh = MeshScope.read(context); // dispose'da context'e bakılmaz
  }

  @override
  void dispose() {
    _ticker?.cancel();
    final mesh = _mesh;
    if (mesh != null && mesh.openChat == widget.person) mesh.openChat = null;
    _text.dispose();
    super.dispose();
  }

  Future<void> _send({int quick = 0}) async {
    final mesh = MeshScope.read(context);
    final t = quick == 0 ? _text.text.trim() : '';
    if (t.isEmpty && quick == 0) return;
    HapticFeedback.selectionClick();
    if (quick == 0) _text.clear();
    setState(() {});
    await mesh.sendChat(widget.person, text: t, quick: quick);
  }

  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final text = Theme.of(context).textTheme;
    final c = mesh.contact(widget.person);
    final msgs = mesh.messages(widget.person).reversed.toList();
    final bytes = utf8Length(_text.text);
    final tokens = mesh.tokensLeft;
    final wait = mesh.secondsToNextToken;
    final textLocked = mesh.onlyQuick || (tokens == 0);
    // Afette insanlar yazmak yerine bunlara basar ve jeton harcamaz. İlk ikisi en önde.
    const quickOrder = [
      1,
      2,
      3,
      4,
      5,
      6,
      10,
      11,
      12,
      13,
      14,
      20,
      21,
      22,
      30,
      31,
      32,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c == null || c.name == '-' ? widget.person : displayName(c.name),
            ),
            Text(
              mesh.isConnected ? connectionSummary(mesh) : 'Karta bağlı değil',
              style: text.bodySmall?.copyWith(color: Colors.white70),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (!mesh.isConnected)
            MaterialBanner(
              content: Text(
                mesh.isBusy
                    ? connectionSummary(mesh)
                    : 'Mesaj göndermek için karta bağlan.',
              ),
              actions: [
                TextButton(
                  onPressed: mesh.isBusy ? null : () => mesh.connect(),
                  child: const Text('Bağlan'),
                ),
              ],
            ),
          Expanded(
            child: msgs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'İlk mesajı gönder. Hazır mesajlar ACİL modda mesaj hakkından düşmez.',
                        textAlign: TextAlign.center,
                        style: text.bodyMedium,
                      ),
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: msgs.length,
                    itemBuilder: (context, i) => _Bubble(
                      msg: msgs[i],
                      onRetry: () => mesh.retry(msgs[i]),
                    ),
                  ),
          ),
          if (tokens != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 4,
              ),
              child: Text(
                mesh.onlyQuick
                    ? 'Ağ çok yoğun: sadece hazır mesaj gönderebilirsin.'
                    : tokens == 0
                    ? 'Mesaj hakkın doldu${wait == null ? '' : ', yenisi ${_mmss(wait)} sonra'}. Hazır mesajlar serbest.'
                    : '$tokens mesaj hakkın kaldı${wait == null ? '' : ' · yenisi ${_mmss(wait)} sonra'}',
                style: text.labelMedium?.copyWith(
                  color: textLocked ? AppColors.danger : AppColors.warning,
                ),
              ),
            ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              children: [
                for (final code in quickOrder)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text(quickMessages[code]!),
                      backgroundColor: code <= 2 ? AppColors.successBg : null,
                      onPressed: () => _send(quick: code),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                4,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      enabled: !textLocked,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: textLocked
                            ? 'Sadece hazır mesaj'
                            : 'Mesaj yaz',
                        counterText: '$bytes/$meshTextMaxBytes',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) {
                        if (utf8Length(v) > meshTextMaxBytes) {
                          final cut = truncateUtf8(v, meshTextMaxBytes);
                          _text.value = TextEditingValue(
                            text: cut,
                            selection: TextSelection.collapsed(
                              offset: cut.length,
                            ),
                          );
                        }
                        setState(() {});
                      },
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Gönder',
                    onPressed: textLocked || _text.text.trim().isEmpty
                        ? null
                        : () => _send(),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _mmss(int s) => s >= 60 ? '${s ~/ 60} dk' : '$s sn';
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg, required this.onRetry});
  final ChatMessage msg;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mine = msg.mine;
    final fg = mine ? Colors.white : null;
    final quick = quickMessages[msg.quick];
    final bad = msg.state == MsgState.timeout || msg.state == MsgState.failed;
    final time =
        '${msg.at.hour.toString().padLeft(2, '0')}:${msg.at.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(
            color: mine
                ? (bad ? AppColors.danger : AppColors.brand)
                : AppColors.cardSurface,
            borderRadius: BorderRadius.circular(16),
            border: mine ? null : Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (quick != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (mine ? Colors.white : AppColors.alpineTeal)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    quick,
                    style: text.labelLarge?.copyWith(
                      color: mine ? Colors.white : AppColors.alpineTeal,
                    ),
                  ),
                ),
              if (msg.text.isNotEmpty)
                Text(msg.text, style: text.bodyLarge?.copyWith(color: fg)),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    mine
                        ? '$time · ${msgStateLabel(msg)}'
                        : (msg.hops != null && msg.hops! > 0
                              ? '$time · ${msg.hops} kart üzerinden'
                              : time),
                    style: text.labelSmall?.copyWith(
                      color: mine ? Colors.white70 : null,
                    ),
                  ),
                  if (mine) ...[const SizedBox(width: 4), MsgTicks(msg.state)],
                ],
              ),
              if (mine && bad)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Tekrar dene'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
