import 'package:flutter/material.dart';

import '../../../core/api_client.dart';
import 'announcement.dart';

/// Panel: duyuru yayınlama formu + son duyurular listesi.
class AnnouncementSection extends StatefulWidget {
  const AnnouncementSection({super.key, this.api});

  final AnnouncementApi? api;

  @override
  State<AnnouncementSection> createState() => _AnnouncementSectionState();
}

class _AnnouncementSectionState extends State<AnnouncementSection> {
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
    _load();
  }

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
      final items = await _api.latest();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (e) {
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
          title: Text('${_level.label} duyurusu'),
          content: const Text('Bu duyuru tüm vatandaşların telefonuna bildirim olarak da gidecek. Yayınlansın mı?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yayınla')),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Duyuru yayınla', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SegmentedButton<AnnouncementLevel>(
                    segments: [
                      for (final l in AnnouncementLevel.values)
                        ButtonSegment(value: l, label: Text(l.label), icon: Icon(l.icon, color: l.color)),
                    ],
                    selected: {_level},
                    onSelectionChanged: _sending ? null : (s) => setState(() => _level = s.first),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _title,
                    enabled: !_sending,
                    maxLength: 200,
                    decoration: const InputDecoration(
                      labelText: 'Başlık',
                      hintText: 'Örn. Fatih Mahallesi su kesintisi',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Başlık gerekli' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _body,
                    enabled: !_sending,
                    maxLength: 2000,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Metin',
                      hintText: 'Ne, nerede, ne zaman? Vatandaş ne yapmalı?',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Metin gerekli' : null,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _sending ? null : _publish,
                      icon: _sending
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.campaign),
                      label: const Text('Yayınla'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text('Son duyurular', style: theme.textTheme.titleMedium)),
            IconButton(tooltip: 'Yenile', onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
          ],
        ),
        if (_loading)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (_loadError != null)
          ListTile(leading: const Icon(Icons.cloud_off), title: Text(_loadError!))
        else if (_items.isEmpty)
          const ListTile(leading: Icon(Icons.inbox), title: Text('Henüz duyuru yok.'))
        else
          for (final a in _items)
            Card(
              child: ListTile(
                leading: Icon(a.level.icon, color: a.level.color),
                title: Text(a.title),
                subtitle: Text(a.body),
                trailing: Text(_formatDate(a.createdAt), style: theme.textTheme.bodySmall),
              ),
            ),
      ],
    );
  }

  static String _formatDate(DateTime? d) {
    if (d == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }
}
