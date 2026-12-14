import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/city_mode_service.dart';
import 'data/panel_controller.dart';
import 'pages/announcements_page.dart';
import 'pages/crisis_page.dart';
import 'pages/overview_page.dart';
import 'pages/twin_page.dart';
import 'pages/reports_page.dart';
import 'pages/system_page.dart';
import 'ui/tokens.dart';
import 'ui/widgets.dart';

/// Panel sayfaları.
enum PanelSection {
  overview('Genel bakış', Icons.space_dashboard_outlined),
  reports('İhbarlar', Icons.inbox_outlined),
  twin('Dijital ikiz', Icons.layers_outlined),
  crisis('Kriz yönetimi', Icons.emergency_outlined),
  announcements('Duyurular', Icons.campaign_outlined),
  system('Sistem', Icons.tune);

  const PanelSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Sayfalar arası geçiş (ör. genel bakıştaki bir ihbara tıklayınca İhbarlar sayfasında açılır).
class PanelNav extends ChangeNotifier {
  PanelNav() {
    SharedPreferences.getInstance().then((p) {
      final v = p.getBool(_collapsedKey);
      if (v != null && v != sidebarCollapsed) {
        sidebarCollapsed = v;
        notifyListeners();
      }
    }).catchError((_) {});
  }

  static const _collapsedKey = 'panel.sidebarCollapsed';

  PanelSection section = PanelSection.overview;
  int? selectedReportId;

  /// Sol menü kapalıysa sadece simgeler görünür.
  bool sidebarCollapsed = false;

  void toggleSidebar() {
    sidebarCollapsed = !sidebarCollapsed;
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setBool(_collapsedKey, sidebarCollapsed)).catchError((_) => false);
  }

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
                    PanelSection.twin => const TwinPage(),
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

  static const expandedWidth = 236.0;
  static const collapsedWidth = 68.0;

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<PanelNav>();
    final data = context.watch<PanelController>();
    final crisis = context.watch<CityModeService>().isCrisis;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: nav.sidebarCollapsed ? collapsedWidth : expandedWidth,
      color: Pt.side,
      child: ClipRect(
        child: LayoutBuilder(builder: (context, c) {
          // Animasyon sırasında taşma olmasın: dar alanda simge düzenine geç.
          final compact = c.maxWidth < 160;
          final serverColor = data.serverReachable ? const Color(0xFF3FB27F) : const Color(0xFFE5484D);
          final serverText = data.serverReachable ? 'Sunucu bağlı' : 'Sunucuya ulaşılamıyor';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: compact ? const EdgeInsets.fromLTRB(0, 22, 0, 26) : const EdgeInsets.fromLTRB(20, 22, 20, 26),
                child: Row(
                  mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(color: Pt.accent, borderRadius: BorderRadius.circular(8)),
                      alignment: Alignment.center,
                      child: const Text('E',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 11),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Erzincan',
                                maxLines: 1,
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                            SizedBox(height: 1),
                            Text('Belediye · AFAD paneli',
                                maxLines: 1, style: TextStyle(color: Pt.sideText, fontSize: 11.5)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (compact)
                const Padding(padding: EdgeInsets.fromLTRB(18, 0, 18, 8), child: Divider(color: Color(0xFF2A2E36)))
              else
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('YÖNETİM',
                      maxLines: 1, style: TextStyle(color: Color(0xFF6E7178), fontSize: 10.5, letterSpacing: 1.1)),
                ),
              for (final s in PanelSection.values)
                _NavItem(
                  section: s,
                  compact: compact,
                  selected: nav.section == s,
                  badge: switch (s) {
                    PanelSection.reports => data.openReports.length,
                    _ => null,
                  },
                  alert: s == PanelSection.crisis && crisis,
                  onTap: () => nav.go(s),
                ),
              const Spacer(),
              if (compact)
                Tooltip(
                  message: '$serverText · Son güncelleme ${formatTime(data.lastUpdated)}',
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    height: 40,
                    decoration: BoxDecoration(color: Pt.sideHover, borderRadius: BorderRadius.circular(8)),
                    alignment: Alignment.center,
                    child: Container(
                        width: 8, height: 8, decoration: BoxDecoration(color: serverColor, shape: BoxShape.circle)),
                  ),
                )
              else
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Pt.sideHover, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      Container(
                          width: 8, height: 8, decoration: BoxDecoration(color: serverColor, shape: BoxShape.circle)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(serverText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500)),
                            Text('Son güncelleme ${formatTime(data.lastUpdated)}',
                                maxLines: 1, style: const TextStyle(color: Pt.sideText, fontSize: 11)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              _CollapseButton(compact: compact, onTap: nav.toggleSidebar),
            ],
          );
        }),
      ),
    );
  }
}

/// Menünün en altındaki aç/kapa düğmesi.
class _CollapseButton extends StatefulWidget {
  const _CollapseButton({required this.compact, required this.onTap});

  final bool compact;
  final VoidCallback onTap;

  @override
  State<_CollapseButton> createState() => _CollapseButtonState();
}

class _CollapseButtonState extends State<_CollapseButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      widget.compact ? Icons.keyboard_double_arrow_right : Icons.keyboard_double_arrow_left,
      size: 18,
      color: _hover ? Colors.white : Pt.sideText,
    );
    return Tooltip(
      message: widget.compact ? 'Menüyü aç' : 'Menüyü daralt',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            height: 44,
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFF2A2E36)))),
            padding: EdgeInsets.symmetric(horizontal: widget.compact ? 0 : 20),
            alignment: widget.compact ? Alignment.center : Alignment.centerLeft,
            child: widget.compact
                ? icon
                : Row(children: [
                    icon,
                    const SizedBox(width: 10),
                    Text('Daralt',
                        maxLines: 1, style: TextStyle(color: _hover ? Colors.white : Pt.sideText, fontSize: 13)),
                  ]),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.badge,
    this.alert = false,
  });

  final PanelSection section;
  final bool selected;
  final bool compact;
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
    final color = sel ? Colors.white : Pt.sideText;
    final hasBadge = widget.badge != null && widget.badge! > 0;

    final Widget content;
    if (widget.compact) {
      content = SizedBox(
        height: 22,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Icon(widget.section.icon, size: 20, color: color),
            if (widget.alert || hasBadge)
              Positioned(
                top: -3,
                right: 8,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: widget.alert ? Pt.danger : const Color(0xFF6B9BD1),
                    shape: BoxShape.circle,
                    border: Border.all(color: Pt.side, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      );
    } else {
      content = Row(
        children: [
          Icon(widget.section.icon, size: 18, color: color),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              widget.section.label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
              style: TextStyle(color: color, fontSize: 13.5, fontWeight: sel ? FontWeight.w600 : FontWeight.w500),
            ),
          ),
          if (widget.alert)
            const Pill(label: 'AKTİF', color: Colors.white, background: Pt.danger)
          else if (hasBadge)
            Text('${widget.badge}', style: const TextStyle(color: Pt.sideText, fontSize: 12, fontFeatures: Pt.tabular)),
        ],
      );
    }

    Widget item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 0 : 10, vertical: 9),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFF2A2E36) : (_hover ? Pt.sideHover : Colors.transparent),
            borderRadius: BorderRadius.circular(7),
          ),
          child: content,
        ),
      ),
    );
    if (widget.compact) {
      final extra = widget.alert ? ' · KRİZ AKTİF' : (hasBadge ? ' · ${widget.badge} açık' : '');
      item = Tooltip(
        message: '${widget.section.label}$extra',
        child: item,
      );
    }
    return item;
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
