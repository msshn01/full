import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/app_navigator.dart';
import '../../core/services.dart';
import '../../utils/launch.dart';
import '../../widgets/ui.dart';
import '../accessibility/assistive.dart';
import 'admin/admin_page.dart';
import 'assembly/assembly_page.dart';
import 'chat/chat_pages.dart';
import 'chat/contact_qr.dart';
import 'guide/quake_guide_page.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_link.dart';
import 'mesh/mesh_protocol.dart';
import 'mesh/mesh_scope.dart';
import 'mesh_widgets.dart';
import 'rescuer/rescuer_page.dart';
import 'search/search_page.dart';
import 'sos/quick_sos.dart';
import 'sos/sos_sheet.dart';

/// Acil sekmesi: internetsiz acil durum ağı (LoRa kartları + Bluetooth).
/// Kriz anında en üstte: bağlı kart, YARDIM İSTE, Güvendeyim, mesajlar.
class EmergencyPage extends StatefulWidget {
  const EmergencyPage({super.key});

  @override
  State<EmergencyPage> createState() => _EmergencyPageState();
}

class _EmergencyPageState extends State<EmergencyPage> {
  StreamSubscription<MeshNotice>? _noticeSub;
  MeshController? _mesh;
  AppNavigator? _navigator;
  bool _autoTried = false;

  /// Asistanın `ASSEMBLY_POINTS` isteği: toplanma alanı haritasını açar.
  void _onNavigate() {
    if (!mounted) return;
    final section = _navigator?.takeSection(AppTab.emergency);
    if (section == 'assembly_points') _push(const AssemblyPointsPage());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mesh = MeshScope.of(context);
    if (_mesh != mesh) {
      _noticeSub?.cancel();
      _mesh = mesh;
      _noticeSub = mesh.notices.listen(_onNotice);
      mesh.location = ServicesScope.of(context).location;
      unawaited(mesh.init());
    }
    if (_navigator == null) {
      _navigator = ServicesScope.of(context).navigator
        ..addListener(_onNavigate);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onNavigate());
    }
    final app = AppScope.of(context);
    mesh.setProfileName(app.user?.firstName);
    // Kriz anında kimse "bağlan"a basmakla uğraşmasın: en yakın karta kendiliğinden bağlan.
    if (app.isCrisis &&
        mesh.autoConnect &&
        !_autoTried &&
        mesh.state == MeshConnState.idle) {
      _autoTried = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(mesh.connect()),
      );
    }
    if (!app.isCrisis) _autoTried = false;
  }

  @override
  void dispose() {
    _navigator?.removeListener(_onNavigate);
    _noticeSub?.cancel();
    super.dispose();
  }

  void _onNotice(MeshNotice n) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    if (n.kind == MeshNoticeKind.rescue) HapticFeedback.vibrate();
    final app = AppScope.read(context);
    if (app.hasDisability(DisabilityKind.vision)) Assistive.say(n.text);
    if (app.hasDisability(DisabilityKind.hearing) &&
        (n.kind == MeshNoticeKind.rescue || n.kind == MeshNoticeKind.message)) {
      Assistive.vibrate(Assistive.noticePattern);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(n.text),
        backgroundColor: switch (n.kind) {
          MeshNoticeKind.error => AppColors.danger,
          MeshNoticeKind.success || MeshNoticeKind.rescue => AppColors.success,
          _ => null,
        },
        duration: Duration(seconds: n.kind == MeshNoticeKind.rescue ? 8 : 4),
        action: n.person == null
            ? null
            : SnackBarAction(
                label: 'Aç',
                textColor: Colors.white,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatPage(person: n.person!),
                  ),
                ),
              ),
      ),
    );
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  Future<void> _safe(MeshController mesh) async {
    HapticFeedback.mediumImpact();
    final err = await mesh.markSafe();
    if (mounted &&
        AppScope.read(context).hasDisability(DisabilityKind.vision)) {
      Assistive.say(err ?? 'Güvende olarak işaretlendin.');
    }
    if (mounted) {
      showMeshResult(context, err, ok: 'Güvende olarak işaretlendin.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final crisis = AppScope.of(context).isCrisis || mesh.networkAcil;
    final text = Theme.of(context).textTheme;
    final status = mesh.myStatus;
    final app = AppScope.of(context);
    final motor = app.hasDisability(DisabilityKind.motor);
    final hearing = app.hasDisability(DisabilityKind.hearing);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _Header(crisis: crisis),
        const SizedBox(height: AppSpacing.md),
        if (app.accessibleMode) ...[
          AlertBox(
            level: StatusLevel.info,
            title:
                'Engelli modu açık: ${app.disabilities.map((d) => d.label).join(', ')}',
            message: [
              'Yardım çağrına "Engelli birey" otomatik eklenir'
                  '${app.disabilityNote.isEmpty ? '' : ' ve notun gider: "${app.disabilityNote}"'}.',
              if (motor) 'YARDIM İSTE tek dokunuşla gider; ayrıntılı form için basılı tut.',
              if (hearing)
                'YARDIM İSTE ve Mesajlar yazılıdır, konuşman gerekmez.',
            ].join(' '),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (status == MeshStatus.ekipYolda) ...[
          const AlertBox(
            level: StatusLevel.ok,
            title: 'Bir kurtarma ekibi sana doğru geliyor',
            message: 'Olduğun yerde kal, sesini duyurmaya çalış ve telefonunu açık tut.',
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _ConnectionCard(mesh: mesh),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          button: true,
          label: motor
              ? 'Yardım iste. Tek dokunuşla, beş saniye sonra gönderilir. Ayrıntılı form için basılı tut.'
              : 'Yardım iste. Kurtarma ekiplerine konumunla yardım çağrısı gönderir.',
          excludeSemantics: true,
          child: SizedBox(
            height: motor ? 110 : 72,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.crisis,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radius),
                ),
                textStyle: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
              onPressed: () =>
                  motor ? quickSos(context) : showSosSheet(context),
              onLongPress: motor ? () => showSosSheet(context) : null,
              icon: const Icon(Icons.sos_rounded, size: 34),
              label: Text(
                mesh.hasActiveSos ? 'YARDIM ÇAĞRINI GÜNCELLE' : 'YARDIM İSTE',
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: motor ? 80 : 56,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.success,
              side: const BorderSide(color: AppColors.success, width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radius),
              ),
            ),
            onPressed: mesh.isBusy ? null : () => _safe(mesh),
            icon: const Icon(Icons.verified_user_rounded),
            label: Text(mesh.hasActiveSos ? 'Kurtarıldım' : 'Güvendeyim'),
          ),
        ),
        if (mesh.mySos != null) ...[
          const SizedBox(height: AppSpacing.md),
          _MySosCard(mesh: mesh),
        ],
        const SizedBox(height: AppSpacing.md),
        _Tile(
          icon: Icons.flag_circle_rounded,
          color: AppColors.success,
          title: 'En yakın toplanma alanı',
          subtitle: 'Harita, mesafe ve yol tarifi (internetsiz de açılır)',
          onTap: () => _push(const AssemblyPointsPage()),
        ),
        _Tile(
          icon: Icons.menu_book_rounded,
          color: AppColors.warning,
          title: 'Deprem anı rehberi',
          subtitle: 'Çök-kapan-tutun, enkaz altında, acil numaralar',
          onTap: () => _push(const QuakeGuidePage()),
        ),
        _Tile(
          icon: Icons.forum_rounded,
          color: AppColors.alpineTeal,
          title: 'Mesajlar',
          subtitle: 'İnternet olmadan yakınlarınla mesajlaş',
          badge: mesh.totalUnread,
          onTap: () => _push(const ChatListPage()),
        ),
        _Tile(
          icon: Icons.qr_code_2_rounded,
          color: AppColors.brand,
          title: 'Kişi kodum',
          subtitle: 'Yakınların bu QR ile seni ekler',
          onTap: () => _push(const MyCodePage()),
        ),
        _Tile(
          icon: Icons.person_search_rounded,
          color: AppColors.copper,
          title: 'Yakınını ara',
          subtitle: 'TC ile durumunu sor (konum paylaşılmaz)',
          onTap: () => _push(const SearchPage()),
        ),
        if (mesh.rescuerMode)
          _Tile(
            icon: Icons.health_and_safety_rounded,
            color: AppColors.crisis,
            title: 'Kurtarıcı ekranı',
            subtitle: 'Yardım bekleyenler, "Aldım", yakındaki telefonlar',
            onTap: () => _push(const RescuerPage()),
          ),
        _Tile(
          icon: Icons.call_rounded,
          color: AppColors.danger,
          title: '112 Acil Çağrı',
          subtitle: hearing
              ? 'Konuşamıyorsan YARDIM İSTE yazılı gider'
              : 'Hat çalışıyorsa önce 112\'yi ara',
          onTap: () => callNumber(context, '112'),
        ),
        const SizedBox(height: AppSpacing.md),
        _SettingsCard(mesh: mesh),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.crisis});
  final bool crisis;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.crisisDeep, AppColors.crisis],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.cell_tower_rounded,
              size: 32,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Acil Durum ve Kriz Merkezi',
                  style: text.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  crisis
                      ? 'İnternetsiz acil durum ağı aktif'
                      : 'İnternet ve baz istasyonu çökse de çalışan ağ',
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

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({required this.mesh});
  final MeshController mesh;

  Future<void> _pickCard(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _CardPicker(mesh: mesh),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final connected = mesh.isConnected;
    final failed = mesh.state == MeshConnState.failed;
    final color = connected
        ? AppColors.success
        : failed
        ? AppColors.danger
        : mesh.isBusy
        ? AppColors.warning
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (mesh.isBusy)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else
                Icon(
                  connected
                      ? Icons.bluetooth_connected_rounded
                      : Icons.bluetooth_disabled_rounded,
                  color: color,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  connectionSummary(mesh),
                  style: text.titleSmall?.copyWith(
                    color: failed ? AppColors.danger : null,
                  ),
                ),
              ),
              if (mesh.useFake)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: StatusChip(
                    level: StatusLevel.info,
                    label: 'Demo kart',
                  ),
                ),
            ],
          ),
          if (connected && (mesh.info?.busy ?? false)) ...[
            const SizedBox(height: AppSpacing.sm),
            const AlertBox(
              level: StatusLevel.warning,
              title: 'Ağ yoğun',
              message: 'Yazı yerine hazır mesajları kullan; yardım çağrıları her zaman önceliklidir.',
            ),
          ],
          if (!connected && !mesh.isBusy && mesh.state != MeshConnState.failed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Binalardaki ve toplanma alanlarındaki acil durum kartlarına Bluetooth ile bağlanırsın. '
                'Kartlar mesajı birbirine aktararak AFAD\'a ve yakınlarına ulaştırır.',
                style: text.bodySmall,
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!connected)
                FilledButton.icon(
                  onPressed: mesh.isBusy ? null : () => mesh.connect(),
                  icon: const Icon(Icons.bluetooth_searching_rounded),
                  label: const Text('Karta bağlan'),
                )
              else
                OutlinedButton.icon(
                  onPressed: () => mesh.disconnect(),
                  icon: const Icon(Icons.link_off_rounded),
                  label: const Text('Ayrıl'),
                ),
              TextButton.icon(
                onPressed: mesh.isBusy ? null : () => _pickCard(context),
                icon: const Icon(Icons.list_rounded),
                label: const Text('Kart seç'),
              ),
              if (mesh.permission == MeshPermission.permanentlyDenied ||
                  mesh.permission == MeshPermission.denied)
                TextButton.icon(
                  onPressed: mesh.openSettings,
                  icon: const Icon(Icons.settings_rounded),
                  label: const Text('Ayarları aç'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardPicker extends StatefulWidget {
  const _CardPicker({required this.mesh});
  final MeshController mesh;

  @override
  State<_CardPicker> createState() => _CardPickerState();
}

class _CardPickerState extends State<_CardPicker> {
  List<CardAd>? _cards;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() => _cards = null);
    final cards = await widget.mesh.scanCards();
    if (mounted) setState(() => _cards = cards);
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Yakındaki kartlar',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: cards == null ? null : _scan,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            if (cards == null)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (cards.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'Kart bulunamadı. Bluetooth açık mı, kart yakında mı?',
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final c in cards)
                ListTile(
                  leading: Icon(switch (c.role) {
                    CardRole.toplanma => Icons.groups_rounded,
                    CardRole.kurtarici => Icons.health_and_safety_rounded,
                    CardRole.merkez => Icons.account_balance_rounded,
                    _ => Icons.apartment_rounded,
                  }, color: c.acil ? AppColors.crisis : AppColors.brand),
                  title: Text(c.name),
                  subtitle: Text(
                    '${c.role?.label ?? 'Kart'} · ${c.acil ? 'ACİL' : 'Normal'} · sinyal ${c.rssi} dBm',
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    unawaited(widget.mesh.connect(card: c));
                  },
                ),
          ],
        ),
      ),
    );
  }
}

class _MySosCard extends StatelessWidget {
  const _MySosCard({required this.mesh});
  final MeshController mesh;

  @override
  Widget build(BuildContext context) {
    final sos = mesh.mySos!;
    final text = Theme.of(context).textTheme;
    final status = mesh.myStatus ?? sos.status;
    final needs = needsFromMask(sos.needs);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: status.color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Yardım çağrım', style: text.titleMedium)),
              MeshStatusPill(status),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _Step(
            done: sos.delivered,
            label: sos.delivered
                ? 'Ağa iletildi'
                : 'Karta gönderilmeyi bekliyor',
          ),
          _Step(
            done: sos.merkezAldi,
            label: sos.merkezAldi
                ? 'AFAD merkezine ulaştı'
                : 'AFAD merkezine iletiliyor',
          ),
          _Step(
            done:
                status == MeshStatus.ekipYolda || status == MeshStatus.guvende,
            label: status == MeshStatus.guvende
                ? 'Güvende (${changedByLabel(mesh.myStatusBy == 0 ? sos.changedBy : mesh.myStatusBy)})'
                : status == MeshStatus.ekipYolda
                ? 'Kurtarma ekibi yolda'
                : 'Kurtarma ekibi bekleniyor',
          ),
          if (needs.isNotEmpty || sos.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [
                ...needs.map((n) => n.label),
                if (sos.people > 1) '${sos.people} kişi',
                if (sos.floor != null) '${sos.floor}. kat',
                if (sos.note.isNotEmpty) '"${sos.note}"',
              ].join(' · '),
              style: text.bodySmall,
            ),
          ],
          if (sos.closed)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: mesh.clearSos,
                child: const Text('Kaldır'),
              ),
            )
          else if (!sos.delivered)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showSosSheet(context),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tekrar gönder'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.done, required this.label});
  final bool done;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Icon(
          done
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 20,
          color: done
              ? AppColors.success
              : Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        minVerticalPadding: 12,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(subtitle),
        trailing: badge > 0
            ? Badge(label: Text('$badge'), backgroundColor: AppColors.crisis)
            : const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

/// Ağ ayarları: ağdaki adım, TC kodu, kurtarıcı modu, demo kart, yetkili girişi.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.mesh});
  final MeshController mesh;

  Future<void> _editName(BuildContext context) async {
    final c = TextEditingController(
      text: mesh.customName ?? displayName(mesh.name),
    );
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Ağda görünen adın'),
        content: TextField(
          controller: c,
          maxLength: 12,
          decoration: const InputDecoration(
            helperText: 'En fazla 12 harf (Türkçe harf 2 sayılır)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (v != null) mesh.setCustomName(v);
  }

  Future<void> _editTc(BuildContext context) async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('TC kimlik numarası (isteğe bağlı)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Numaran telefonda saklanmaz ve ağa gitmez. Sadece ondan türetilen 6 haneli kod gider; '
              'yakınların seni "Yakınını ara" ile bulabilir.',
            ),
            TextField(
              controller: c,
              keyboardType: TextInputType.number,
              maxLength: 11,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
          ],
        ),
        actions: [
          if (mesh.tcCode != null)
            TextButton(
              onPressed: () => Navigator.pop(d, ''),
              child: const Text('Sil'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    c.clear();
    if (v == null) return;
    final ok = mesh.setTc(v);
    if (context.mounted) {
      showMeshResult(
        context,
        ok ? null : 'Geçersiz TC kimlik numarası.',
        ok: v.isEmpty
            ? 'TC kodu silindi.'
            : 'TC kodun kaydedildi (numaran değil).',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: Text('Ağ ayarları', style: text.titleMedium),
          ),
          ListTile(
            leading: const Icon(Icons.badge_rounded),
            title: Text('Adım: ${displayName(mesh.name)}'),
            subtitle: Text('Kişi kimliğim: ${mesh.personId}'),
            onTap: () => _editName(context),
          ),
          ListTile(
            leading: const Icon(Icons.fingerprint_rounded),
            title: Text(
              mesh.tcCode == null ? 'TC kodu eklenmedi' : 'TC kodu eklendi',
            ),
            subtitle: const Text('İsteğe bağlı: yakınların seni arayabilsin'),
            onTap: () => _editTc(context),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.health_and_safety_rounded),
            title: const Text('Kurtarıcı modu'),
            subtitle: const Text('Gönüllü ya da ekip: yardım bekleyenleri gör'),
            value: mesh.rescuerMode,
            onChanged: (v) => mesh.setRescuerMode(v),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.developer_board_rounded),
            title: const Text('Demo kart'),
            subtitle: const Text('Gerçek kart yokken ağı sahte kartla göster'),
            value: mesh.useFake,
            onChanged: (v) => mesh.setUseFake(v),
          ),
          ListTile(
            leading: const Icon(Icons.admin_panel_settings_rounded),
            title: const Text('Yetkili girişi'),
            subtitle: const Text(
              'Belediye / AFAD: mod, kayıt kapatma, kart kurulumu',
            ),
            onTap: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const AdminPage())),
          ),
        ],
      ),
    );
  }
}
