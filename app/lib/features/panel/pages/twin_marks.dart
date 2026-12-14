import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/api_client.dart';
import '../data/twin_models.dart';
import '../ui/tokens.dart';

/// Yol detayında "Elle işaretle": belediye yolu kapalı / buzlu / karlı işaretler ya da işareti kaldırır.
/// İşaret vatandaş haritasında ve asistanın yol cevaplarında da görünür.
class RoadMarkEditor extends StatefulWidget {
  const RoadMarkEditor({super.key, required this.road, required this.client, required this.enabled,
      required this.onChanged});

  final TwinRoad road;
  final ApiClient client;

  /// Geçmiş gösterilirken kapalı.
  final bool enabled;
  final VoidCallback onChanged;

  @override
  State<RoadMarkEditor> createState() => _RoadMarkEditorState();
}

class _RoadMarkEditorState extends State<RoadMarkEditor> {
  static const _durations = [(3, '3 saat'), (12, '12 saat'), (24, '24 saat'), (0, 'Kaldırılana kadar')];

  String _kind = 'CLOSED';
  int _hours = 12;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void didUpdateWidget(covariant RoadMarkEditor old) {
    super.didUpdateWidget(old);
    if (old.road.id != widget.road.id) {
      _note.clear();
      _error = null;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _mark() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.client.post('/api/panel/twin/road-marks', {
        'roadId': widget.road.id,
        'kind': _kind,
        'note': _note.text.trim(),
        'hours': _hours,
      });
      _note.clear();
      widget.onChanged();
    } catch (e) {
      setState(() => _error = e is ApiException ? e.message : 'Sunucuya ulaşılamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear(RoadMark m) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // ApiClient'ta delete yok (ortak dosya); aynı başlıklarla doğrudan gönderilir.
      final res = await http.delete(widget.client.uri('/api/panel/twin/road-marks/${m.id}'),
          headers: await widget.client.headers());
      if (res.statusCode >= 300 && res.statusCode != 404) {
        throw ApiException(res.statusCode, 'İşaret kaldırılamadı');
      }
      widget.onChanged();
    } catch (e) {
      setState(() => _error = e is ApiException ? e.message : 'Sunucuya ulaşılamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.road.mark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Pt.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pt.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_road_outlined, size: 17, color: Pt.ink2),
              const SizedBox(width: 6),
              const Expanded(
                child: Text('Elle işaretle', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
              if (_busy) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Vatandaş haritasında ve asistan cevaplarında da görünür.',
              style: TextStyle(fontSize: 11.5, color: Pt.ink3)),
          const SizedBox(height: 10),
          if (!widget.enabled)
            const Text('Geçmiş gösterilirken işaretleme yapılamaz. Canlı\'ya dönün.',
                style: TextStyle(fontSize: 12.5, color: Pt.ink3))
          else if (m != null)
            ..._current(m)
          else
            ..._form(),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(fontSize: 12, color: Pt.danger)),
          ],
        ],
      ),
    );
  }

  List<Widget> _current(RoadMark m) => [
        Row(
          children: [
            Icon(markIcon(m.kind), size: 18, color: markColor(m.kind)),
            const SizedBox(width: 6),
            Text(markLabel(m.kind), style: TextStyle(fontWeight: FontWeight.w600, color: markColor(m.kind))),
            const Spacer(),
            Text(m.expiresAt == null ? 'Süresiz' : '${_hm(m.expiresAt!)}\'e kadar',
                style: const TextStyle(fontSize: 12, color: Pt.ink3)),
          ],
        ),
        if ((m.note ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(m.note!, style: const TextStyle(fontSize: 12.5, color: Pt.ink2)),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _clear(m),
          icon: const Icon(Icons.undo, size: 16),
          label: const Text('İşareti kaldır'),
        ),
      ];

  List<Widget> _form() => [
        SegmentedButton<String>(
          segments: [
            for (final k in const ['CLOSED', 'ICE', 'SNOW'])
              ButtonSegment(value: k, label: Text(markLabel(k)), icon: Icon(markIcon(k), size: 16)),
          ],
          selected: {_kind},
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _note,
          maxLength: 200,
          decoration: const InputDecoration(
            isDense: true,
            hintText: 'Not (ör. altyapı çalışması, tuzlama yapıldı)',
            counterText: '',
          ),
          style: const TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text('Süre', style: TextStyle(fontSize: 12.5, color: Pt.ink2)),
            const SizedBox(width: 10),
            DropdownButton<int>(
              value: _hours,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: [
                for (final (h, l) in _durations)
                  DropdownMenuItem(value: h, child: Text(l, style: const TextStyle(fontSize: 13))),
              ],
              onChanged: (v) => setState(() => _hours = v ?? 12),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _busy ? null : _mark,
              style: FilledButton.styleFrom(backgroundColor: markColor(_kind)),
              child: const Text('İşaretle'),
            ),
          ],
        ),
      ];
}

String markLabel(String kind) => switch (kind) {
      'CLOSED' => 'Kapalı',
      'ICE' => 'Buzlu',
      'SNOW' => 'Karlı',
      _ => kind,
    };

IconData markIcon(String kind) => switch (kind) {
      'CLOSED' => Icons.block,
      'ICE' => Icons.ac_unit,
      _ => Icons.cloudy_snowing,
    };

Color markColor(String kind) => switch (kind) {
      'CLOSED' => const Color(0xFF7A1010),
      'ICE' => const Color(0xFF0E6E95),
      _ => const Color(0xFF5B6772),
    };

String _hm(DateTime d) {
  final l = d.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(l.day)}.${two(l.month)} ${two(l.hour)}:${two(l.minute)}';
}
