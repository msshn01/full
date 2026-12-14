import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/api_client.dart';
import '../../../core/models/categories.dart';
import '../../../core/models/report.dart';
import '../data/panel_controller.dart';
import '../panel_page.dart';
import '../ui/city_map.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

enum _Sort { urgency, newest, support }

/// İhbarlar: filtreler, liste/harita, seçili ihbarın detayı ve durum değiştirme.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _search = TextEditingController();
  String? _status; // null = açık olanlar (alındı + işlemde)
  bool _all = false;
  String? _category;
  int _minUrgency = 1;
  _Sort _sort = _Sort.urgency;
  bool _mapView = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Report> _filter(List<Report> source) {
    final q = _search.text.trim().toLowerCase();
    final list = source.where((r) {
      if (_all) {
        // hepsi
      } else if (_status == null) {
        if (r.status == ReportStatuses.resolved) return false;
      } else if (r.status != _status) {
        return false;
      }
      if (_category != null && r.category != _category) return false;
      if (r.urgency < _minUrgency) return false;
      if (q.isNotEmpty) {
        final hay = '${r.id} ${r.description} ${r.neighborhood} ${r.department} ${ReportCategories.label(r.category)}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    list.sort(switch (_sort) {
      _Sort.urgency => (a, b) {
          final u = b.urgency.compareTo(a.urgency);
          return u != 0 ? u : (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
        },
      _Sort.newest => (a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      _Sort.support => (a, b) => b.supportCount.compareTo(a.supportCount),
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<PanelController>();
    final nav = context.watch<PanelNav>();
    final list = _filter(data.reports);
    final selected = data.reports.where((r) => r.id == nav.selectedReportId).firstOrNull;
    final categories = {for (final r in data.reports) r.category}.toList()
      ..sort((a, b) => ReportCategories.label(a).compareTo(ReportCategories.label(b)));

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'İhbarlar',
            subtitle:
                'Vatandaşlardan gelen ihbar, arıza ve yardım talepleri. Triyaj modeli kategori ve aciliyeti önerir.',
            actions: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: _segStyle,
                segments: const [
                  ButtonSegment(value: false, icon: Icon(Icons.view_list_outlined, size: 17), label: Text('Liste')),
                  ButtonSegment(value: true, icon: Icon(Icons.map_outlined, size: 17), label: Text('Harita')),
                ],
                selected: {_mapView},
                onSelectionChanged: (s) => setState(() => _mapView = s.first),
              ),
            ],
          ),
          _filters(categories, list.length),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Surface(
                    padding: EdgeInsets.zero,
                    child: _mapView
                        ? Padding(
                            padding: const EdgeInsets.all(6),
                            child: CityMap(
                              focus: selected == null ? null : LatLng(selected.lat, selected.lng),
                              pins: [
                                for (final r in list)
                                  MapPin(
                                    lat: r.lat,
                                    lng: r.lng,
                                    color: r.status == ReportStatuses.resolved ? Pt.success : Pt.urgency(r.urgency),
                                    size: 10.0 + r.urgency * 1.5,
                                    selected: r.id == selected?.id,
                                    tooltip: '#${r.id} ${ReportCategories.label(r.category)}',
                                    onTap: () => nav.selectReport(r.id),
                                  ),
                              ],
                              legend: Row(mainAxisSize: MainAxisSize.min, children: [
                                for (final u in [5, 4, 3, 2]) LegendItem(color: Pt.urgency(u), label: '$u'),
                                const LegendItem(color: Pt.success, label: 'Çözüldü'),
                              ]),
                            ),
                          )
                        : _table(list, selected, nav),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: selected == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(left: Pt.gap),
                          child: SizedBox(
                            width: 380,
                            child: _ReportDetail(
                              key: ValueKey(selected.id),
                              report: selected,
                              onClose: () => nav.selectReport(null),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static final _segStyle = SegmentedButton.styleFrom(
    visualDensity: VisualDensity.compact,
    side: const BorderSide(color: Pt.borderStrong),
    selectedBackgroundColor: Pt.accentSoft,
    selectedForegroundColor: Pt.accent,
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
  );

  Widget _filters(List<String> categories, int count) {
    Widget chip(String label, bool on, VoidCallback tap) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Text(label),
            selected: on,
            onSelected: (_) => setState(tap),
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            labelStyle: TextStyle(
                fontSize: 13, color: on ? Pt.accent : Pt.ink2, fontWeight: on ? FontWeight.w600 : FontWeight.w500),
            selectedColor: Pt.accentSoft,
            backgroundColor: Pt.surface,
            side: BorderSide(color: on ? Pt.accent.withValues(alpha: 0.35) : Pt.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
          ),
        );

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 260,
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Ara: açıklama, mahalle, birim, no',
              prefixIcon: const Icon(Icons.search, size: 18, color: Pt.ink3),
              prefixIconConstraints: const BoxConstraints(minWidth: 38),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: [
          chip('Açık', !_all && _status == null, () {
            _all = false;
            _status = null;
          }),
          chip('Alındı', !_all && _status == ReportStatuses.received, () {
            _all = false;
            _status = ReportStatuses.received;
          }),
          chip('İşlemde', !_all && _status == ReportStatuses.inProgress, () {
            _all = false;
            _status = ReportStatuses.inProgress;
          }),
          chip('Çözüldü', !_all && _status == ReportStatuses.resolved, () {
            _all = false;
            _status = ReportStatuses.resolved;
          }),
          chip('Tümü', _all, () => _all = true),
        ]),
        _Dropdown<String?>(
          value: _category,
          items: [
            const DropdownMenuItem(value: null, child: Text('Tüm kategoriler')),
            for (final c in categories) DropdownMenuItem(value: c, child: Text(ReportCategories.label(c))),
          ],
          onChanged: (v) => setState(() => _category = v),
        ),
        _Dropdown<int>(
          value: _minUrgency,
          items: const [
            DropdownMenuItem(value: 1, child: Text('Her aciliyet')),
            DropdownMenuItem(value: 3, child: Text('Aciliyet 3+')),
            DropdownMenuItem(value: 4, child: Text('Aciliyet 4+')),
            DropdownMenuItem(value: 5, child: Text('Sadece 5')),
          ],
          onChanged: (v) => setState(() => _minUrgency = v ?? 1),
        ),
        _Dropdown<_Sort>(
          value: _sort,
          items: const [
            DropdownMenuItem(value: _Sort.urgency, child: Text('Sırala: aciliyet')),
            DropdownMenuItem(value: _Sort.newest, child: Text('Sırala: en yeni')),
            DropdownMenuItem(value: _Sort.support, child: Text('Sırala: destek sayısı')),
          ],
          onChanged: (v) => setState(() => _sort = v ?? _Sort.urgency),
        ),
        Text('$count kayıt', style: const TextStyle(color: Pt.ink3, fontSize: 12.5)),
      ],
    );
  }

  Widget _table(List<Report> list, Report? selected, PanelNav nav) {
    const head = TextStyle(fontSize: 11.5, color: Pt.ink3, fontWeight: FontWeight.w600, letterSpacing: 0.3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: const BoxDecoration(
            color: Pt.surfaceMuted,
            border: Border(bottom: BorderSide(color: Pt.border)),
            borderRadius: BorderRadius.vertical(top: Radius.circular(Pt.radius)),
          ),
          child: const Row(children: [
            SizedBox(width: 64, child: Text('NO', style: head)),
            SizedBox(width: 92, child: Text('ACİLİYET', style: head)),
            Expanded(flex: 5, child: Text('İHBAR', style: head)),
            Expanded(flex: 2, child: Text('MAHALLE', style: head)),
            Expanded(flex: 2, child: Text('BİRİM', style: head)),
            SizedBox(width: 96, child: Text('DURUM', style: head)),
            SizedBox(width: 84, child: Text('ZAMAN', style: head, textAlign: TextAlign.right)),
          ]),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyState(icon: Icons.filter_alt_off_outlined, text: 'Bu filtrelerle eşleşen ihbar yok.')
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final r = list[i];
                    return _Row(report: r, selected: r.id == selected?.id, onTap: () => nav.selectReport(r.id));
                  },
                ),
        ),
      ],
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({required this.report, required this.selected, required this.onTap});

  final Report report;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: widget.selected ? Pt.accentSoft : (_hover ? Pt.surfaceMuted : Pt.surface),
            border: Border(
              bottom: const BorderSide(color: Pt.border),
              left: BorderSide(color: widget.selected ? Pt.accent : Colors.transparent, width: 3),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 61,
                child: Text('#${r.id ?? "—"}',
                    style: const TextStyle(color: Pt.ink3, fontSize: 12.5, fontFeatures: Pt.tabular)),
              ),
              SizedBox(width: 92, child: Align(alignment: Alignment.centerLeft, child: UrgencyMeter(r.urgency))),
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${ReportCategories.label(r.category)} · ${reportTypeLabels[r.type] ?? r.type}',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(r.description ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Pt.ink2, fontSize: 12.5)),
                    ],
                  ),
                ),
              ),
              Expanded(
                  flex: 2, child: Text(r.neighborhood ?? '—', style: const TextStyle(fontSize: 13, color: Pt.ink2))),
              Expanded(
                flex: 2,
                child: Text(r.department ?? '—',
                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Pt.ink2)),
              ),
              SizedBox(width: 96, child: Align(alignment: Alignment.centerLeft, child: StatusChip(r.status))),
              SizedBox(
                width: 84,
                child: Text(timeAgo(r.createdAt),
                    textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, color: Pt.ink3)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dropdown<T> extends StatelessWidget {
  const _Dropdown({required this.value, required this.items, required this.onChanged});

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Pt.surface,
        border: Border.all(color: Pt.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isDense: true,
          icon: const Icon(Icons.expand_more, size: 18, color: Pt.ink3),
          style: const TextStyle(fontSize: 13, color: Pt.ink),
          dropdownColor: Pt.surface,
          borderRadius: BorderRadius.circular(8),
          focusColor: Colors.transparent,
        ),
      ),
    );
  }
}

/// Seçili ihbarın detayı.
class _ReportDetail extends StatefulWidget {
  const _ReportDetail({super.key, required this.report, required this.onClose});

  final Report report;
  final VoidCallback onClose;

  @override
  State<_ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<_ReportDetail> {
  bool _saving = false;

  Future<void> _setStatus(String status) async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<PanelController>().updateStatus(widget.report, status);
      messenger.showSnackBar(SnackBar(
          content: Text('#${widget.report.id} durumu "${ReportStatuses.labels[status]}" olarak güncellendi.')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e.statusCode == 401 || e.statusCode == 403
              ? 'Yetki hatası: panel anahtarı (ADMIN_KEY) yanlış.'
              : 'Durum güncellenemedi: ${e.message}')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Sunucuya ulaşılamadı. Durum güncellenmedi.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    final t = Theme.of(context).textTheme;
    return Surface(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 12),
            child: Row(
              children: [
                Text('İhbar #${r.id}', style: t.titleMedium),
                const SizedBox(width: 10),
                StatusChip(r.status),
                const Spacer(),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close, size: 18, color: Pt.ink3),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(ReportCategories.label(r.category), style: t.titleLarge),
                const SizedBox(height: 4),
                Text('${reportTypeLabels[r.type] ?? r.type} · ${formatDate(r.createdAt)}',
                    style: t.bodySmall?.copyWith(color: Pt.ink3)),
                const SizedBox(height: 14),
                Text(r.description ?? 'Açıklama yok.', style: t.bodyMedium?.copyWith(fontSize: 14)),
                if (r.photoUrl != null) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      r.photoUrl!,
                      height: 180,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 60,
                        color: Pt.surfaceMuted,
                        alignment: Alignment.center,
                        child: const Text('Fotoğraf yüklenemedi', style: TextStyle(color: Pt.ink3)),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _kv('Aciliyet', UrgencyMeter(r.urgency)),
                _kv('Mahalle', Text(r.neighborhood ?? '—')),
                _kv('Yönlendirilen birim', Text(r.department ?? 'Atanmadı')),
                _kv('Destek', Text('${r.supportCount} kişi "ben de yaşıyorum" dedi')),
                _kv(
                    'Konum',
                    Text('${r.lat.toStringAsFixed(5)}, ${r.lng.toStringAsFixed(5)}',
                        style: const TextStyle(fontFeatures: Pt.tabular))),
                const SizedBox(height: 14),
                _TriageBox(report: r),
                const SizedBox(height: 14),
                SizedBox(
                  height: 170,
                  child: CityMap(
                    focus: LatLng(r.lat, r.lng),
                    zoom: 15.5,
                    pins: [MapPin(lat: r.lat, lng: r.lng, color: Pt.urgency(r.urgency), size: 16)],
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                if (r.status == ReportStatuses.received)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saving ? null : () => _setStatus(ReportStatuses.inProgress),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('İşleme al'),
                    ),
                  ),
                if (r.status != ReportStatuses.resolved) ...[
                  if (r.status == ReportStatuses.received) const SizedBox(width: 8),
                  Expanded(
                    child: r.status == ReportStatuses.inProgress
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: Pt.success),
                            onPressed: _saving ? null : () => _setStatus(ReportStatuses.resolved),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Çözüldü olarak işaretle'),
                          )
                        : OutlinedButton.icon(
                            onPressed: _saving ? null : () => _setStatus(ReportStatuses.resolved),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Çözüldü'),
                          ),
                  ),
                ] else
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : () => _setStatus(ReportStatuses.inProgress),
                      icon: const Icon(Icons.undo, size: 18),
                      label: const Text('Yeniden aç'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, Widget v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 132, child: Text(k, style: const TextStyle(color: Pt.ink3, fontSize: 13))),
            Expanded(child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 13), child: v)),
          ],
        ),
      );
}

/// Triyaj sonucu: kim sınıflandırdı, ne kadar emin.
class _TriageBox extends StatelessWidget {
  const _TriageBox({required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) {
    final source = report.classificationSource;
    final (label, desc) = switch (source) {
      'MODEL' => ('Triyaj modeli', 'Kendi modelimiz sınıflandırdı.'),
      'LLM' => ('Yedek: dil modeli', 'Model emin olamadı, Gemini sınıflandırdı.'),
      'RULES' => ('Yedek: kurallar', 'Anahtar kelime kurallarıyla sınıflandırıldı.'),
      'USER' => ('Vatandaş seçimi', 'Kategoriyi vatandaş seçti.'),
      _ => ('Bilinmiyor', 'Sınıflandırma kaynağı kayıtlı değil.'),
    };
    final conf = report.confidence;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Pt.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Pt.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_tree_outlined, size: 15, color: Pt.ink2),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const Spacer(),
              if (conf != null)
                Text('Güven %${(conf * 100).round()}',
                    style: const TextStyle(fontSize: 12.5, color: Pt.ink2, fontFeatures: Pt.tabular)),
            ],
          ),
          const SizedBox(height: 4),
          Text(desc, style: const TextStyle(fontSize: 12.5, color: Pt.ink3)),
          if (conf != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: conf.clamp(0, 1),
                minHeight: 5,
                backgroundColor: Pt.border,
                color: conf >= 0.6 ? Pt.success : Pt.warning,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
