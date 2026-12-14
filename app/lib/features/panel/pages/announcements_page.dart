import 'package:flutter/material.dart';

import '../../../core/api_client.dart';
import '../announcements/announcement.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Duyurular: yayınlama formu + telefonda nasıl görüneceği + yayınlanmış duyurular.
class AnnouncementsPage extends StatefulWidget {
  const AnnouncementsPage({super.key, this.api});

  final AnnouncementApi? api;

  @override
  State<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends State<AnnouncementsPage> {
  late final AnnouncementApi _api = widget.api ?? AnnouncementApi();
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  AnnouncementLevel _level = AnnouncementLevel.info;

  List<Announcement> _items = const [];
  bool _loading = true;
  bool _sending = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _title.addListener(_rebuild);
    _body.addListener(_rebuild);
    _load();
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final items = await _api.latest(limit: 50);
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'Duyurular yüklenemedi. Sunucu açık mı?');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _publish() async {
    if (!_formKey.currentState!.validate()) return;
    if (_level != AnnouncementLevel.info) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('${_level.label} duyurusu yayınlansın mı?'),
          content: const SizedBox(
            width: 400,
            child: Text('Bu duyuru bütün vatandaşların telefonuna bildirim olarak da gidecek.',
                style: TextStyle(color: Pt.ink2, height: 1.5)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _levelColor(_level)),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Yayınla'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _sending = true);
    try {
      final saved = await _api.publish(_title.text.trim(), _body.text.trim(), _level);
      if (!mounted) return;
      _title.clear();
      _body.clear();
      setState(() {
        _items = [saved, ..._items];
        _level = AnnouncementLevel.info;
      });
      _snack('Duyuru yayınlandı.');
    } on ApiException catch (e) {
      _snack(e.statusCode == 401 || e.statusCode == 403
          ? 'Yetki hatası: panel anahtarı (ADMIN_KEY) yanlış.'
          : 'Duyuru yayınlanamadı: ${e.message}');
    } catch (_) {
      _snack('Sunucuya ulaşılamadı. Duyuru yayınlanmadı.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  static Color _levelColor(AnnouncementLevel l) => switch (l) {
        AnnouncementLevel.info => Pt.accent,
        AnnouncementLevel.warning => Pt.warning,
        AnnouncementLevel.emergency => Pt.danger,
      };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(
            title: 'Duyurular',
            subtitle: 'Uygulamada görünen duyurular. Uyarı ve acil duyurular telefonlara bildirim olarak da gider.',
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 460, child: _composer()),
              const SizedBox(width: Pt.gap),
              Expanded(child: _list()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    return PanelCard(
      title: 'Yeni duyuru',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Önem', style: TextStyle(fontSize: 12.5, color: Pt.ink2, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final l in AnnouncementLevel.values) ...[
                  if (l != AnnouncementLevel.values.first) const SizedBox(width: 8),
                  Expanded(child: _levelOption(l)),
                ],
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              enabled: !_sending,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Başlık', hintText: 'Örn. Fatih Mahallesi su kesintisi'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Başlık gerekli' : null,
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _body,
              enabled: !_sending,
              maxLength: 2000,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Metin',
                hintText: 'Ne, nerede, ne zaman? Vatandaş ne yapmalı?',
                alignLabelWithHint: true,
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Metin gerekli' : null,
            ),
            const SizedBox(height: 10),
            const Text('Önizleme', style: TextStyle(fontSize: 12.5, color: Pt.ink2, fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            _preview(),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _levelColor(_level)),
              onPressed: _sending ? null : _publish,
              icon: _sending
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, size: 17),
              label: Text(_level == AnnouncementLevel.info ? 'Yayınla' : 'Yayınla ve bildirim gönder'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _levelOption(AnnouncementLevel l) {
    final on = _level == l;
    final c = _levelColor(l);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: _sending ? null : () => setState(() => _level = l),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: on ? c.withValues(alpha: 0.08) : Pt.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? c : Pt.border, width: on ? 1.4 : 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(l.icon, size: 16, color: on ? c : Pt.ink3),
            const SizedBox(width: 6),
            Text(l.label,
                style: TextStyle(
                    fontSize: 13, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? c : Pt.ink2)),
          ],
        ),
      ),
    );
  }

  /// Telefondaki bildirimin taslağı.
  Widget _preview() {
    final c = _levelColor(_level);
    final title = _title.text.trim().isEmpty ? 'Duyuru başlığı' : _title.text.trim();
    final body = _body.text.trim().isEmpty ? 'Duyuru metni burada görünecek.' : _body.text.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Pt.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Pt.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(7)),
            child: Icon(_level.icon, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Text('Erzincan', style: TextStyle(fontSize: 11.5, color: Pt.ink3)),
                  const Text(' · şimdi', style: TextStyle(fontSize: 11.5, color: Pt.ink3)),
                  const Spacer(),
                  if (_level != AnnouncementLevel.info)
                    Text('BİLDİRİM', style: TextStyle(fontSize: 10.5, color: c, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 2),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                Text(body,
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Pt.ink2)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list() {
    return PanelCard(
      title: 'Yayınlanan duyurular',
      subtitle: _loading || _loadError != null ? null : '${_items.length} duyuru',
      trailing: IconButton(
        tooltip: 'Yenile',
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh, size: 18, color: Pt.ink2),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: _loading
          ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
          : _loadError != null
              ? EmptyState(
                  icon: Icons.cloud_off_outlined,
                  text: _loadError!,
                  action: OutlinedButton(onPressed: _load, child: const Text('Tekrar dene')),
                )
              : _items.isEmpty
                  ? const EmptyState(icon: Icons.campaign_outlined, text: 'Henüz duyuru yok.')
                  : Column(
                      children: [
                        for (var i = 0; i < _items.length; i++) ...[
                          if (i > 0) const Divider(),
                          _AnnouncementRow(item: _items[i], color: _levelColor(_items[i].level)),
                        ],
                      ],
                    ),
    );
  }
}

class _AnnouncementRow extends StatelessWidget {
  const _AnnouncementRow({required this.item, required this.color});

  final Announcement item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
              width: 3, height: 40, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(child: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
                  Pill(label: item.level.label, color: color),
                ]),
                const SizedBox(height: 4),
                Text(item.body, style: const TextStyle(color: Pt.ink2, fontSize: 13)),
                const SizedBox(height: 6),
                Text(formatDate(item.createdAt), style: const TextStyle(color: Pt.ink3, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
