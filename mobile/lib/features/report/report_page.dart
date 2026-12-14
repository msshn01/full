import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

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
import 'my_reports_page.dart';
import 'report_repository.dart';
import 'report_visuals.dart';

/// Fotoğraf seçici: testlerde sahtesi verilir.
typedef PhotoPicker = Future<Uint8List?> Function(ImageSource source);

Future<Uint8List?> _pickWithImagePicker(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 75,
  );
  return file?.readAsBytes();
}

/// Bildir sekmesi: ihbar / arıza / yardım formu.
///
/// Asistanın "İhbar formunu aç" butonu formu önceden doldurur (`prefill`).
/// Asistan ihbarı göndermez: kullanıcı kontrol edip kendisi gönderir.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, this.repository, this.pickPhoto});

  /// Testlerde sahte gönderici verilir; yoksa Spring sunucusu kullanılır.
  final ReportRepository? repository;

  /// Testlerde sahte fotoğraf seçici verilir; yoksa kamera / galeri açılır.
  final PhotoPicker? pickPhoto;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final _description = TextEditingController();

  /// Asistanın verdiği tür. Kullanıcı kategori seçince tür kategoriden çıkar.
  ReportType? _prefillType;
  ReportCategory? _category;
  bool _fromAssistant = false;

  Uint8List? _photo;
  ReportPrediction? _prediction;
  Timer? _predictTimer;
  int _predictSeq = 0;

  bool _sending = false;
  String? _error;
  ReportReceipt? _receipt;

  /// "Ben de yaşıyorum": yakında açık, başkasına ait aynı ihbar.
  MyReport? _nearby;
  String? _nearbyKey;
  int _nearbySeq = 0;
  bool _supporting = false;
  String? _supportError;

  /// Destek verildikten sonra gösterilen ihbar.
  MyReport? _supported;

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
    _predictTimer?.cancel();
    _description.dispose();
    super.dispose();
  }

  /// Asistandan gelen ön bilgiyi forma yazar.
  void _onNavigate() {
    final prefill = _navigator?.takePrefill(AppTab.report);
    if (prefill == null || !mounted) return;
    final draft = ReportDraft.fromPrefill(prefill);
    setState(() {
      _prefillType = draft.type;
      _category = draft.category;
      _description.text = draft.description;
      _fromAssistant = true;
      _receipt = null;
      _supported = null;
      _error = null;
    });
    _refreshLocation();
    _schedulePrediction();
  }

  /// Yazmayı bırakınca triyaj tahmini istenir (jüriye "kendi modelimiz" gösterilir).
  void _schedulePrediction() {
    _predictTimer?.cancel();
    final text = _description.text.trim();
    if (text.length < 8) {
      if (_prediction != null) setState(() => _prediction = null);
      return;
    }
    _predictTimer = Timer(const Duration(milliseconds: 900), () async {
      final seq = ++_predictSeq;
      final result = await _repository.classify(text, at: _here);
      if (!mounted || seq != _predictSeq) return;
      setState(() => _prediction = result);
      _checkNearby();
    });
  }

  /// Bu kategoride "Ben de yaşıyorum" sorulmaz: acil durumlar ve kişiye özel konular.
  static const _noSupportCodes = {'GUVENLIK', 'SOSYAL_YARDIM', 'DIGER'};

  /// Kategori (seçim, yoksa tahmin) ve konum belliyse yakındaki aynı ihbarı arar.
  /// Kategori ya da konum değişmedikçe tekrar sormaz; geç gelen eski cevap yok sayılır.
  void _checkNearby() {
    if (!mounted) return;
    final category = _category ?? _prediction?.category;
    final here = _here;
    final crisis = AppScope.read(context).isCrisis;
    if (category == null ||
        here == null ||
        crisis ||
        category.crisis ||
        _noSupportCodes.contains(category.code)) {
      _nearbySeq++;
      _nearbyKey = null;
      if (_nearby != null || _supportError != null) {
        setState(() {
          _nearby = null;
          _supportError = null;
        });
      }
      return;
    }
    final key =
        '${category.code}@${here.lat.toStringAsFixed(4)},'
        '${here.lng.toStringAsFixed(4)}';
    if (key == _nearbyKey) return;
    _nearbyKey = key;
    final seq = ++_nearbySeq;
    _repository
        .nearby(category, here)
        .catchError((Object _) => const <MyReport>[])
        .then((list) {
          if (!mounted || seq != _nearbySeq) return;
          final open = list.where(
            (r) => r.status != ReportStatus.resolved && !r.isMine,
          );
          setState(() {
            _nearby = open.isEmpty ? null : open.first;
            _supportError = null;
          });
        });
  }

  Future<void> _support() async {
    final target = _nearby;
    if (target == null || _supporting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _supporting = true;
      _supportError = null;
    });
    try {
      final updated = await _repository.support(target.id);
      if (!mounted) return;
      setState(() {
        _supporting = false;
        _supported =
            updated ??
            MyReport(
              id: target.id,
              category: target.category,
              description: '',
              status: target.status,
              supportCount: target.supportCount + 1,
            );
        _clearForm();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _supporting = false;
        _supportError =
            'Destek gönderilemedi, ihbarını normal şekilde gönderebilirsin.';
      });
    }
  }

  /// Gönderim ya da destek sonrası form boşalır.
  void _clearForm() {
    _fromAssistant = false;
    _description.clear();
    _category = null;
    _prefillType = null;
    _photo = null;
    _prediction = null;
    _predictTimer?.cancel();
    _predictSeq++;
    _nearby = null;
    _nearbyKey = null;
    _nearbySeq++;
    _supportError = null;
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final bytes = await (widget.pickPhoto ?? _pickWithImagePicker)(source);
      if (bytes == null || !mounted) return;
      setState(() => _photo = bytes);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Fotoğraf alınamadı. İhbarı fotoğrafsız da gönderebilirsiniz.',
          ),
        ),
      );
    }
  }

  void _openMyReports() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyReportsPage(repository: _repository),
      ),
    );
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
    _checkNearby();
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
    type:
        _category?.type ??
        _prefillType ??
        (AppScope.read(context).isCrisis ? ReportType.acil : ReportType.ihbar),
    category: _category,
    description: _description.text,
    photo: _photo,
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
        _clearForm();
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
    _supported = null;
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
        _Header(accent: accent, onMyReports: _openMyReports),
        const SizedBox(height: AppSpacing.md),
        if (_supported != null)
          FadeSlideIn(
            child: _SupportedCard(report: _supported!, onNew: _newReport),
          )
        else if (_receipt != null)
          FadeSlideIn(
            child: _ReceiptCard(
              receipt: _receipt!,
              onNew: _newReport,
              onTrack: _openMyReports,
            ),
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
      type: _prefillType ?? ReportType.ihbar,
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
      if (_prefillType == ReportType.acil || isCrisis) ...[
        _EmergencyCallHint(onCall: () => callNumber(context, '112')),
        const SizedBox(height: AppSpacing.sm),
      ],
      const SectionHeader(
        title: 'Ne oldu?',
        subtitle: 'Emin değilsen seçme, yazdığından otomatik bulunur',
        icon: Icons.touch_app_rounded,
      ),
      _CategoryGrid(
        categories: categories,
        selected: _category,
        suggested: _category == null ? _prediction?.category : null,
        onTap: (c) {
          setState(() => _category = _category == c ? null : c);
          _checkNearby();
        },
      ),
      const SizedBox(height: AppSpacing.md),
      const SectionHeader(title: 'Anlat', icon: Icons.edit_note_rounded),
      TextField(
        controller: _description,
        minLines: 3,
        maxLines: 6,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) {
          setState(() {});
          _schedulePrediction();
        },
        decoration: InputDecoration(
          hintText: isCrisis
              ? 'Ne gördün, tam olarak nerede? Örn: Fatih Mahallesi\'nde '
                    'enkaz altından ses geliyor.'
              : 'Ne oldu, tam olarak nerede? Örn: Hükümet Caddesi\'nde sokak '
                    'lambası yanmıyor.',
          border: const OutlineInputBorder(),
        ),
      ),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _prediction == null
            ? const SizedBox.shrink()
            : Padding(
                key: ValueKey(_prediction!.category.code),
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _PredictionCard(
                  prediction: _prediction!,
                  chosen: _category,
                  onUse: () =>
                      setState(() => _category = _prediction!.category),
                ),
              ),
      ),
      if (_nearby != null && !isCrisis) ...[
        FadeSlideIn(
          child: _NearbyCard(
            report: _nearby!,
            supporting: _supporting,
            onSupport: _support,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      if (_supportError != null) ...[
        AlertBox(level: StatusLevel.warning, title: _supportError!),
        const SizedBox(height: AppSpacing.sm),
      ],
      _PhotoPickerRow(
        photo: _photo,
        onCamera: () => _addPhoto(ImageSource.camera),
        onGallery: () => _addPhoto(ImageSource.gallery),
        onRemove: () => setState(() => _photo = null),
      ),
      const SizedBox(height: AppSpacing.sm),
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
        height: 56,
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
      if (!_draft.isValid && !_sending) ...[
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Göndermek için ne olduğunu kısaca yaz.',
          style: text.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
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
  const _Header({required this.accent, required this.onMyReports});

  final Color accent;
  final VoidCallback onMyReports;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: accent,
            ),
            onPressed: onMyReports,
            icon: const Icon(Icons.history_rounded),
            label: const Text('Bildirimlerim · durum takibi'),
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
  const _ReceiptCard({
    required this.receipt,
    required this.onNew,
    required this.onTrack,
  });

  final ReportReceipt receipt;
  final VoidCallback onNew;
  final VoidCallback onTrack;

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
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.success,
                ),
                onPressed: onTrack,
                icon: const Icon(Icons.history_rounded),
                label: const Text('Durumunu takip et'),
              ),
              OutlinedButton.icon(
                onPressed: onNew,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Yeni ihbar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kategoriler: renkli ikonlu büyük kutular (3 sütun).
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.categories,
    required this.selected,
    required this.suggested,
    required this.onTap,
  });

  final List<ReportCategory> categories;
  final ReportCategory? selected;
  final ReportCategory? suggested;
  final ValueChanged<ReportCategory> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = AppSpacing.sm;
        final columns = box.maxWidth > 520 ? 4 : 3;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in categories)
              SizedBox(
                width: width,
                child: _CategoryTile(
                  category: c,
                  selected: c == selected,
                  suggested: c == suggested,
                  onTap: () => onTap(c),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.selected,
    required this.suggested,
    required this.onTap,
  });

  final ReportCategory category;
  final bool selected;
  final bool suggested;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = category.color;
    return Semantics(
      button: true,
      selected: selected,
      label: '${category.label}${suggested ? ', önerilen' : ''}',
      excludeSemantics: true,
      child: Material(
        color: selected ? color : AppColors.cardSurface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected || suggested
                    ? color
                    : Theme.of(context).colorScheme.outlineVariant,
                width: selected || suggested ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.2)
                            : color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        category.icon,
                        color: selected ? Colors.white : color,
                        size: 26,
                      ),
                    ),
                    if (selected)
                      const Positioned(
                        right: -6,
                        top: -6,
                        child: Icon(
                          Icons.check_circle,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  category.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(
                    color: selected ? Colors.white : null,
                    height: 1.15,
                  ),
                ),
                if (suggested)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      'önerilen',
                      style: text.labelSmall?.copyWith(color: color),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Triyaj tahmini: kategori, aciliyet, birim ve tahminin kaynağı.
class _PredictionCard extends StatelessWidget {
  const _PredictionCard({
    required this.prediction,
    required this.chosen,
    required this.onUse,
  });

  final ReportPrediction prediction;
  final ReportCategory? chosen;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = prediction;
    final color = p.category.color;
    final urgency = p.urgency;
    final details = [
      if (urgency != null) 'Aciliyet $urgency/5',
      if (p.department != null && p.department!.isNotEmpty) p.department!,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Otomatik tahmin: ${p.category.label}',
                  style: text.titleSmall,
                ),
                if (details.isNotEmpty) Text(details, style: text.bodySmall),
                Text(
                  'Kaynak: ${p.sourceLabel}',
                  style: text.bodySmall?.copyWith(color: color),
                ),
              ],
            ),
          ),
          if (chosen == null)
            TextButton(onPressed: onUse, child: const Text('Seç'))
          else if (chosen != p.category)
            Tooltip(
              message: 'Senin seçimin geçerli',
              child: Icon(Icons.person_rounded, color: color),
            ),
        ],
      ),
    );
  }
}

/// Fotoğraf: kamera / galeri, eklenince küçük önizleme.
class _PhotoPickerRow extends StatelessWidget {
  const _PhotoPickerRow({
    required this.photo,
    required this.onCamera,
    required this.onGallery,
    required this.onRemove,
  });

  final Uint8List? photo;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = photo;
    if (p != null) {
      return Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(p, width: 76, height: 76, fit: BoxFit.cover),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text('Fotoğraf eklendi', style: text.titleSmall)),
          TextButton.icon(
            onPressed: onRemove,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Kaldır'),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onCamera,
            icon: const Icon(Icons.photo_camera_rounded),
            label: const Text('Fotoğraf çek'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onGallery,
            icon: const Icon(Icons.photo_library_rounded),
            label: const Text('Galeriden'),
          ),
        ),
      ],
    );
  }
}

/// "Bu sorun yakınında bildirilmiş" kartı: baştan yazmak yerine tek dokunuşla destek.
class _NearbyCard extends StatelessWidget {
  const _NearbyCard({
    required this.report,
    required this.supporting,
    required this.onSupport,
  });

  final MyReport report;
  final bool supporting;
  final VoidCallback onSupport;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final category = report.category;
    final color = category?.color ?? AppColors.brand;
    final subtitle = [
      category?.label ?? 'İhbar',
      '${report.peopleCount} kişi',
      report.status.label,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CategoryIcon(category),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bu sorun yakınında bildirilmiş',
                      style: text.titleMedium,
                    ),
                    Text(subtitle, style: text.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            container: true,
            button: true,
            enabled: !supporting,
            label:
                'Ben de yaşıyorum. Yakındaki ${category?.label ?? ''} ihbarına '
                'destek ver, yeni ihbar yazmadan.',
            excludeSemantics: true,
            child: SizedBox(
              height: 56,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: supporting ? null : onSupport,
                icon: supporting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.front_hand_rounded),
                label: Text(supporting ? 'Gönderiliyor…' : 'Ben de yaşıyorum'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Farklı bir sorunsa aşağıdan ihbarını gönderebilirsin.',
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Destek verildikten sonraki sonuç.
class _SupportedCard extends StatelessWidget {
  const _SupportedCard({required this.report, required this.onNew});

  final MyReport report;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.successBg,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.volunteer_activism_rounded,
            size: 56,
            color: AppColors.success,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Desteğin eklendi', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Bu sorunu toplam ${report.peopleCount} kişi bildirdi',
            style: text.bodyLarge,
            textAlign: TextAlign.center,
          ),
          if (report.category != null) ...[
            const SizedBox(height: 4),
            Text(
              '${report.category!.label} · ${report.status.label}',
              style: text.bodyMedium,
            ),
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
