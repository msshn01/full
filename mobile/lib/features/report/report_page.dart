import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/app_navigator.dart';
import '../../core/location/location_service.dart';
import '../../core/server/api_client.dart';
import '../../core/services.dart';
import '../../utils/launch.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';
import 'report_models.dart';
import 'report_repository.dart';

/// Bildir sekmesi: ihbar / arıza / yardım formu.
///
/// Asistanın "İhbar formunu aç" butonu formu önceden doldurur (`prefill`).
/// Asistan ihbarı göndermez: kullanıcı kontrol edip kendisi gönderir.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, this.repository});

  /// Testlerde sahte gönderici verilir; yoksa Spring sunucusu kullanılır.
  final ReportRepository? repository;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final _description = TextEditingController();

  ReportType _type = ReportType.ihbar;
  ReportCategory? _category;
  bool _fromAssistant = false;

  bool _sending = false;
  String? _error;
  ReportReceipt? _receipt;

  GeoPoint? _here;
  bool _locating = false;

  AppNavigator? _navigator;
  LocationProvider? _location;
  late ReportRepository _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Bir kez kurulur; didChangeDependencies birçok kez çağrılabilir.
    if (_navigator == null) {
      final services = ServicesScope.of(context);
      _repository = widget.repository ?? ServerReportRepository(services.api);
      _location = services.location..status.addListener(_refreshLocation);
      _navigator = services.navigator..addListener(_onNavigate);
      _onNavigate(); // açılmadan önce bırakılmış bir istek olabilir
      _refreshLocation();
    }
  }

  @override
  void dispose() {
    _navigator?.removeListener(_onNavigate);
    _location?.status.removeListener(_refreshLocation);
    _description.dispose();
    super.dispose();
  }

  /// Asistandan gelen ön bilgiyi forma yazar.
  void _onNavigate() {
    final prefill = _navigator?.takePrefill(AppTab.report);
    if (prefill == null || !mounted) return;
    final draft = ReportDraft.fromPrefill(prefill);
    setState(() {
      _type = draft.type;
      _category = draft.category;
      _description.text = draft.description;
      _fromAssistant = true;
      _receipt = null;
      _error = null;
    });
    _refreshLocation();
  }

  Future<void> _refreshLocation() async {
    final location = _location;
    if (location == null || _locating) return;
    setState(() => _locating = true);
    final here = await location.current();
    if (!mounted) return;
    setState(() {
      _here = here ?? _here;
      _locating = false;
    });
  }

  Future<void> _askLocation() async {
    final location = _location;
    if (location == null) return;
    final status = location.status.value;
    if (status == LocationStatus.deniedForever ||
        status == LocationStatus.serviceOff) {
      await location.openSettings();
    } else {
      await location.requestPermission();
    }
    await _refreshLocation();
  }

  ReportDraft get _draft => ReportDraft(
    type: _type,
    category: _category,
    description: _description.text,
  );

  Future<void> _submit() async {
    final draft = _draft;
    if (!draft.isValid || _sending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final here = await _location?.current();
      final receipt = await _repository.submit(draft, at: here);
      if (!mounted) return;
      setState(() {
        _receipt = receipt;
        _sending = false;
        _fromAssistant = false;
        _description.clear();
        _category = null;
        _type = ReportType.ihbar;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        // Sunucu cevap verdiyse (statusCode var) bağlantı sorunu değildir:
        // ihbar ucu henüz hazır değil ya da ihbarı kabul etmedi.
        _error = e.statusCode != null
            ? 'Sunucu ihbarı şu an kabul etmiyor. Yazdıklarınız silinmedi; biraz '
                  'sonra tekrar deneyin ya da 153 Alo Belediye\'yi arayın.'
            : 'Sunucuya ulaşılamadı. Yazdıklarınız silinmedi; bağlantınızı '
                  'kontrol edip tekrar deneyin.';
      });
    }
  }

  void _newReport() => setState(() {
    _receipt = null;
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final isCrisis = AppScope.of(context).isCrisis;
    final accent = isCrisis ? AppColors.crisis : AppColors.copper;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        _Header(accent: accent),
        const SizedBox(height: AppSpacing.md),
        if (_receipt != null)
          FadeSlideIn(
            child: _ReceiptCard(receipt: _receipt!, onNew: _newReport),
          )
        else
          ..._form(context, isCrisis, accent),
      ],
    );
  }

  List<Widget> _form(BuildContext context, bool isCrisis, Color accent) {
    final text = Theme.of(context).textTheme;
    final categories = ReportCategory.visible(
      crisisMode: isCrisis,
      type: _type,
      selected: _category,
    );
    final canSend = _draft.isValid && !_sending;

    return [
      if (_fromAssistant) ...[
        const AlertBox(
          level: StatusLevel.info,
          title: 'Asistan formu sizin için doldurdu',
          message: 'Bilgileri kontrol edin, gerekirse düzeltin ve kendiniz gönderin.',
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      if (_type == ReportType.acil || isCrisis) ...[
        _EmergencyCallHint(onCall: () => callNumber(context, '112')),
        const SizedBox(height: AppSpacing.sm),
      ],
      const SectionHeader(title: 'Tür', icon: Icons.label_rounded),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final t in ReportType.values)
            ChoiceChip(
              label: Text(t.label),
              selected: _type == t,
              onSelected: (_) => setState(() => _type = t),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      const SectionHeader(
        title: 'Kategori',
        subtitle: 'Emin değilseniz boş bırakın, otomatik belirlenir',
        icon: Icons.category_rounded,
      ),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final c in categories)
            ChoiceChip(
              label: Text(c.label),
              selected: _category == c,
              onSelected: (on) => setState(() => _category = on ? c : null),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      const SectionHeader(title: 'Açıklama', icon: Icons.edit_note_rounded),
      TextField(
        controller: _description,
        minLines: 4,
        maxLines: 8,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          hintText:
              'Ne oldu, tam olarak nerede? Örn: Hükümet Caddesi\'nde sokak '
              'lambası yanmıyor.',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      _LocationRow(
        here: _here,
        locating: _locating,
        status: _location?.status.value ?? LocationStatus.unknown,
        onFix: _askLocation,
      ),
      if (_error != null) ...[
        const SizedBox(height: AppSpacing.sm),
        AlertBox(
          level: StatusLevel.danger,
          title: 'İhbar gönderilemedi',
          message: _error,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => callNumber(context, '153'),
            icon: const Icon(Icons.call_rounded),
            label: const Text('153 Alo Belediye\'yi ara'),
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      SizedBox(
        height: AppSpacing.minTouch,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: canSend ? _submit : null,
          icon: _sending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.send_rounded),
          label: Text(_sending ? 'Gönderiliyor…' : 'İhbarı gönder'),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'İhbarınız konumu ve cihaz kimliğiyle belediyeye iletilir. '
        'Ad, telefon veya TC istenmez.',
        style: text.bodySmall,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: AppSpacing.lg),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, accent.withValues(alpha: 0.82)],
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.campaign_rounded,
              size: 30,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sorun ve Yardım Bildir',
                  style: text.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  'Belediyeye konumuyla birlikte iletin',
                  style: text.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyCallHint extends StatelessWidget {
  const _EmergencyCallHint({required this.onCall});

  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hayati tehlike varsa önce 112\'yi arayın.',
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: onCall,
            child: const Text('112'),
          ),
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.here,
    required this.locating,
    required this.status,
    required this.onFix,
  });

  final GeoPoint? here;
  final bool locating;
  final LocationStatus status;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (IconData icon, Color color, String label, String? action) = switch ((
      here,
      status,
    )) {
      (final GeoPoint p, _) => (
        Icons.my_location_rounded,
        AppColors.success,
        p.accuracyM == null
            ? 'Konumunuz ihbara eklenecek'
            : 'Konumunuz ihbara eklenecek (±${p.accuracyM!.round()} m)',
        null,
      ),
      (_, LocationStatus.serviceOff) => (
        Icons.location_disabled_rounded,
        AppColors.warning,
        'Telefonun konumu kapalı: ihbar konumsuz gider',
        'Aç',
      ),
      (_, LocationStatus.denied || LocationStatus.deniedForever) => (
        Icons.location_off_rounded,
        AppColors.warning,
        'Konum izni yok: ihbar konumsuz gider',
        'İzin ver',
      ),
      _ when locating => (
        Icons.location_searching_rounded,
        AppColors.info,
        'Konum alınıyor…',
        null,
      ),
      _ => (
        Icons.location_searching_rounded,
        AppColors.info,
        'Konum henüz alınamadı',
        'Tekrar dene',
      ),
    };

    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: text.bodyMedium?.copyWith(color: color)),
        ),
        if (action != null) TextButton(onPressed: onFix, child: Text(action)),
      ],
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.receipt, required this.onNew});

  final ReportReceipt receipt;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final details = [
      if (receipt.id != null) 'Takip numarası: #${receipt.id}',
      if (receipt.urgency != null) 'Aciliyet: ${receipt.urgency}/5',
      if (receipt.department != null) 'İlgili birim: ${receipt.department}',
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 56,
            color: AppColors.success,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('İhbarınız alındı', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Belediye ekipleri inceleyecek. Teşekkür ederiz.',
            style: text.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            for (final d in details) Text(d, style: text.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onNew,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Yeni ihbar'),
          ),
        ],
      ),
    );
  }
}
