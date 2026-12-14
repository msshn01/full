import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/city_mode_service.dart';
import 'data/panel_controller.dart';
import 'pages/announcements_page.dart';
import 'pages/crisis_page.dart';
import 'pages/overview_page.dart';
import 'pages/reports_page.dart';
import 'pages/system_page.dart';
import 'ui/tokens.dart';
import 'ui/widgets.dart';

/// Panel sayfaları.
enum PanelSection {
  overview('Genel bakış', Icons.space_dashboard_outlined),
  reports('İhbarlar', Icons.inbox_outlined),
  crisis('Kriz yönetimi', Icons.emergency_outlined),
  announcements('Duyurular', Icons.campaign_outlined),
  system('Sistem', Icons.tune);

  const PanelSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Sayfalar arası geçiş (ör. genel bakıştaki bir ihbara tıklayınca İhbarlar sayfasında açılır).
class PanelNav extends ChangeNotifier {
  PanelSection section = PanelSection.overview;
  int? selectedReportId;

  void go(PanelSection s, {int? reportId}) {
    section = s;
    if (reportId != null) selectedReportId = reportId;
    notifyListeners();
  }

  void selectReport(int? id) {
    selectedReportId = id;
    notifyListeners();
  }
}

/// Belediye / AFAD web paneli (sahibi: Temel): kenar çubuğu + üst çubuk + seçili sayfa.
class PanelPage extends StatelessWidget {
  const PanelPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => PanelController()..start()),
        ChangeNotifierProvider(create: (_) => PanelNav()),
      ],
      child: const _Shell(),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell();

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<PanelNav>();
    final crisis = context.watch<CityModeService>();
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          // Panel masaüstü için tasarlandı; dar pencerede ezilmek yerine yatay kayar.
          const minWidth = 1180.0;
          final shell = _body(nav, crisis);
          if (c.maxWidth >= minWidth) return shell;
          return Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: minWidth, height: c.maxHeight, child: shell),
            ),
          );
        },
      ),
    );
  }

  Widget _body(PanelNav nav, CityModeService crisis) {
    return Row(
      children: [
        const _Sidebar(),
        Expanded(
          child: Column(
            children: [
              if (crisis.isCrisis) _CrisisBanner(message: crisis.state.message),
              const _TopBar(),
              Expanded(
                child: KeyedSubtree(
                  key: ValueKey(nav.section),
                  child: switch (nav.section) {
                    PanelSection.overview => const OverviewPage(),
                    PanelSection.reports => const ReportsPage(),
                    PanelSection.crisis => const CrisisPage(),
                    PanelSection.announcements => const AnnouncementsPage(),
                    PanelSection.system => const SystemPage(),
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<PanelNav>();
    final data = context.watch<PanelController>();
    final crisis = context.watch<CityModeService>().isCrisis;
    return Container(
      width: 236,
      color: Pt.side,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: Pt.accent, borderRadius: BorderRadius.circular(8)),
                  alignment: Alignment.center,
                  child:
                      const Text('E', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Erzincan',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                      SizedBox(height: 1),
                      Text('Belediye · AFAD paneli', style: TextStyle(color: Pt.sideText, fontSize: 11.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('YÖNETİM', style: TextStyle(color: Color(0xFF6E7178), fontSize: 10.5, letterSpacing: 1.1)),
          ),
          for (final s in PanelSection.values)
            _NavItem(
              section: s,
              selected: nav.section == s,
              badge: switch (s) {
                PanelSection.reports => data.openReports.length,
                _ => null,
              },
              alert: s == PanelSection.crisis && crisis,
              onTap: () => nav.go(s),
            ),
          const Spacer(),
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Pt.sideHover, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: data.serverReachable ? const Color(0xFF3FB27F) : const Color(0xFFE5484D),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(data.serverReachable ? 'Sunucu bağlı' : 'Sunucuya ulaşılamıyor',
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
                      Text('Son güncelleme ${formatTime(data.lastUpdated)}',
                          style: const TextStyle(color: Pt.sideText, fontSize: 11)),
                    ],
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

class _NavItem extends StatefulWidget {
  const _NavItem({required this.section, required this.selected, required this.onTap, this.badge, this.alert = false});

  final PanelSection section;
  final bool selected;
  final VoidCallback onTap;
  final int? badge;
  final bool alert;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFF2A2E36) : (_hover ? Pt.sideHover : Colors.transparent),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              Icon(widget.section.icon, size: 18, color: sel ? Colors.white : Pt.sideText),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  widget.section.label,
                  style: TextStyle(
                    color: sel ? Colors.white : Pt.sideText,
                    fontSize: 13.5,
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (widget.alert)
                const Pill(label: 'AKTİF', color: Colors.white, background: Pt.danger)
              else if (widget.badge != null && widget.badge! > 0)
                Text('${widget.badge}',
                    style: const TextStyle(color: Pt.sideText, fontSize: 12, fontFeatures: Pt.tabular)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final data = context.watch<PanelController>();
    final city = context.watch<CityModeService>();
    final nav = context.watch<PanelNav>();
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: Pt.surface,
        border: Border(bottom: BorderSide(color: Pt.border)),
      ),
      child: Row(
        children: [
          Text('Panel', style: const TextStyle(color: Pt.ink3, fontSize: 13)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.chevron_right, size: 16, color: Pt.ink3),
          ),
          Text(nav.section.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const Spacer(),
          if (data.usingDemo)
            Tooltip(
              message: 'Sunucuda henüz olmayan uçlar için örnek veri gösteriliyor: '
                  '${data.demoSources.map(_sourceLabel).join(", ")}',
              child: const Pill(label: 'Örnek veri', color: Pt.warning, icon: Icons.science_outlined),
            ),
          const SizedBox(width: 10),
          city.offline
              ? const Pill(label: 'Şehir modu bilinmiyor', color: Pt.ink3, dot: true)
              : city.isCrisis
                  ? const Pill(label: 'KRİZ MODU', color: Pt.danger, dot: true)
                  : const Pill(label: 'Normal mod', color: Pt.success, dot: true),
          const SizedBox(width: 14),
          Container(width: 1, height: 22, color: Pt.border),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Verileri yenile',
            onPressed: () {
              data.refresh();
              city.refresh();
            },
            icon: const Icon(Icons.refresh, size: 19, color: Pt.ink2),
          ),
        ],
      ),
    );
  }

  static String _sourceLabel(String s) => switch (s) {
        'reports' => 'ihbarlar',
        'safety' => 'güvenlik bildirimleri',
        'assembly' => 'toplanma alanları',
        _ => s,
      };
}

class _CrisisBanner extends StatelessWidget {
  const _CrisisBanner({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Pt.danger,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 9),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          const Text('Kriz modu aktif',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          if (message != null && message!.isNotEmpty) ...[
            const Text('  ·  ', style: TextStyle(color: Colors.white70)),
            Expanded(
              child: Text(message!,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13)),
            ),
          ] else
            const Spacer(),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 10)),
            onPressed: () => context.read<PanelNav>().go(PanelSection.crisis),
            child: const Text('Kriz ekranına git →'),
          ),
        ],
      ),
    );
  }
}
