import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/city_mode_service.dart';
import 'data/panel_controller.dart';
import 'pages/announcements_page.dart';
import 'pages/crisis_page.dart';
import 'pages/overview_page.dart';
import 'pages/twin_page.dart';
import 'pages/operations_page.dart';
import 'pages/reports_page.dart';
import 'pages/system_page.dart';
import 'ui/tokens.dart';
import 'ui/widgets.dart';

/// Panel sayfaları.
enum PanelSection {
  overview('Genel bakış', Icons.space_dashboard_rounded),
  reports('İhbarlar', Icons.inbox_rounded),
  twin('Dijital ikiz', Icons.layers_rounded),
  operations('Akıllı operasyonlar', Icons.auto_graph_rounded),
  crisis('Kriz yönetimi', Icons.emergency_rounded),
  announcements('Duyurular', Icons.campaign_rounded),
  system('Sistem', Icons.tune_rounded);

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

/// Belediye / AFAD web paneli (sahibi: Temel): yüzen buzlu cam kenar çubuğu + üst çubuk + seçili sayfa.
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

class _Shell extends StatefulWidget {
  const _Shell();

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  final _hScroll = ScrollController();

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<PanelNav>();
    final crisis = context.watch<CityModeService>();
    return Scaffold(
      backgroundColor: Pt.bg,
      body: Stack(
        children: [
          // Apple Liquid Glass için yumuşak ortam ışığı katmanı.
          const Positioned.fill(child: _AmbientCanvas()),
          LayoutBuilder(
            builder: (context, c) {
              // Panel masaüstü için tasarlandı; dar pencerede ezilmek yerine yatay kayar.
              const minWidth = 1180.0;
              final shell = _body(nav, crisis);
              if (c.maxWidth >= minWidth) return shell;
              return Scrollbar(
                controller: _hScroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _hScroll,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(width: minWidth, height: c.maxHeight, child: shell),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _body(PanelNav nav, CityModeService crisis) {
    return Row(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 14, 0, 14),
          child: _Sidebar(),
        ),
        Expanded(
          child: Column(
            children: [
              if (crisis.isCrisis) _CrisisBanner(message: crisis.state.message),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 24, 0),
                child: _TopBar(),
              ),
              Expanded(
                child: KeyedSubtree(
                  key: ValueKey(nav.section),
                  child: switch (nav.section) {
                    PanelSection.overview => const OverviewPage(),
                    PanelSection.reports => const ReportsPage(),
                    PanelSection.twin => const TwinPage(),
                    PanelSection.operations => const OperationsPage(),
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

/// Hafif mavi-gümüş geçişli Apple tuval zemini (buzlu cam yüzeylere derinlik verir).
class _AmbientCanvas extends StatelessWidget {
  const _AmbientCanvas();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE9F0FA), Color(0xFFF3F5F9), Color(0xFFECEFF7)],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -140,
              left: -80,
              child: Container(
                width: 460,
                height: 460,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Pt.accent.withValues(alpha: 0.11), Pt.accent.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -180,
              right: -100,
              child: Container(
                width: 520,
                height: 520,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Pt.indigo.withValues(alpha: 0.08), Pt.indigo.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar();

  static const expandedWidth = 246.0;
  static const collapsedWidth = 74.0;

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<PanelNav>();
    final data = context.watch<PanelController>();
    final crisis = context.watch<CityModeService>().isCrisis;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: nav.sidebarCollapsed ? collapsedWidth : expandedWidth,
      child: GlassBox(
        radius: 24,
        blur: 26,
        shadows: Pt.cardShadow,
        child: ClipRect(
          child: LayoutBuilder(builder: (context, c) {
            final compact = c.maxWidth < 160;
            final serverColor = data.serverReachable ? Pt.successBright : Pt.dangerBright;
            final serverText = data.serverReachable ? 'Sunucu bağlı' : 'Sunucuya ulaşılamıyor';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: compact ? const EdgeInsets.fromLTRB(0, 20, 0, 22) : const EdgeInsets.fromLTRB(18, 20, 18, 22),
                  child: Row(
                    mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Pt.accent, Pt.indigo],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Pt.accent.withValues(alpha: 0.32),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'E',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                        ),
                      ),
                      if (!compact) ...[
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Erzincan',
                                maxLines: 1,
                                style: TextStyle(
                                  color: Pt.ink,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: 1),
                              Text(
                                'Belediye · AFAD Paneli',
                                maxLines: 1,
                                style: TextStyle(color: Pt.ink3, fontSize: 11.5, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (compact)
                  const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 10), child: Divider(color: Pt.border))
                else
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      'YÖNETİM',
                      maxLines: 1,
                      style: TextStyle(
                        color: Pt.ink3,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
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
                      height: 42,
                      decoration: BoxDecoration(
                        color: Pt.surfaceMuted.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Pt.border),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: serverColor,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: serverColor.withValues(alpha: 0.5), blurRadius: 6)],
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                    decoration: BoxDecoration(
                      color: Pt.surfaceMuted.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Pt.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: serverColor,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: serverColor.withValues(alpha: 0.5), blurRadius: 6)],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                serverText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Pt.ink, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Son güncelleme ${formatTime(data.lastUpdated)}',
                                maxLines: 1,
                                style: const TextStyle(color: Pt.ink3, fontSize: 11),
                              ),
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
      widget.compact ? Icons.keyboard_double_arrow_right_rounded : Icons.keyboard_double_arrow_left_rounded,
      size: 18,
      color: _hover ? Pt.ink : Pt.ink3,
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
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Pt.border))),
            padding: EdgeInsets.symmetric(horizontal: widget.compact ? 0 : 20),
            alignment: widget.compact ? Alignment.center : Alignment.centerLeft,
            child: widget.compact
                ? icon
                : Row(children: [
                    icon,
                    const SizedBox(width: 10),
                    Text(
                      'Daralt',
                      maxLines: 1,
                      style: TextStyle(color: _hover ? Pt.ink : Pt.ink2, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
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
    final fg = sel ? Pt.accent : (_hover ? Pt.ink : Pt.sideText);
    final hasBadge = widget.badge != null && widget.badge! > 0;

    final Widget content;
    if (widget.compact) {
      content = SizedBox(
        height: 22,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Icon(widget.section.icon, size: 20, color: fg),
            if (widget.alert || hasBadge)
              Positioned(
                top: -3,
                right: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: widget.alert ? Pt.dangerBright : Pt.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      );
    } else {
      content = Row(
        children: [
          Icon(widget.section.icon, size: 19, color: fg),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              widget.section.label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              softWrap: false,
              style: TextStyle(
                color: sel ? Pt.ink : fg,
                fontSize: 13.5,
                fontWeight: sel ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: -0.1,
              ),
            ),
          ),
          if (widget.alert)
            const Pill(label: 'AKTİF', color: Colors.white, background: Pt.dangerBright)
          else if (hasBadge)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: sel ? Pt.accent : const Color(0x140F172A),
                borderRadius: BorderRadius.circular(Pt.radiusPill),
              ),
              child: Text(
                '${widget.badge}',
                style: TextStyle(
                  color: sel ? Colors.white : Pt.ink2,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: Pt.tabular,
                ),
              ),
            ),
        ],
      );
    }

    Widget item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 0 : 12, vertical: 10),
          decoration: BoxDecoration(
            color: sel
                ? Pt.accent.withValues(alpha: 0.12)
                : (_hover ? Pt.sideHover : Colors.transparent),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: sel ? Pt.accent.withValues(alpha: 0.22) : Colors.transparent,
              width: 1,
            ),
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
    return GlassBox(
      radius: 18,
      blur: 22,
      shadows: Pt.cardShadow,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Pt.surfaceMuted.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(Pt.radiusPill),
              border: Border.all(color: Pt.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Panel', style: TextStyle(color: Pt.ink3, fontSize: 12.5, fontWeight: FontWeight.w500)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 5),
                  child: Icon(Icons.chevron_right_rounded, size: 15, color: Pt.ink3),
                ),
                Text(
                  nav.section.label,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: Pt.ink),
                ),
              ],
            ),
          ),
          const Spacer(),
          if (data.usingDemo) ...[
            Tooltip(
              message: 'Sunucuda henüz olmayan uçlar için örnek veri gösteriliyor: '
                  '${data.demoSources.map(_sourceLabel).join(", ")}',
              child: const Pill(label: 'Örnek veri', color: Pt.warning, icon: Icons.science_outlined),
            ),
            const SizedBox(width: 10),
          ],
          city.offline
              ? const Pill(label: 'Şehir modu bilinmiyor', color: Pt.ink3, dot: true)
              : city.isCrisis
                  ? const Pill(label: 'KRİZ MODU', color: Pt.dangerBright, dot: true)
                  : const Pill(label: 'Normal mod', color: Pt.success, dot: true),
          const SizedBox(width: 12),
          Container(width: 1, height: 20, color: Pt.border),
          const SizedBox(width: 10),
          Tooltip(
            message: 'Verileri yenile',
            child: InkWell(
              onTap: () {
                data.refresh();
                city.refresh();
              },
              borderRadius: BorderRadius.circular(Pt.radiusPill),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Pt.surfaceMuted.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                  border: Border.all(color: Pt.border),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.refresh_rounded, size: 18, color: Pt.ink2),
              ),
            ),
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
      margin: const EdgeInsets.fromLTRB(20, 14, 24, 0),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFF3B30), Color(0xFFD92D20)]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Pt.dangerBright.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 19),
          const SizedBox(width: 10),
          const Text(
            'Kriz modu aktif',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
          ),
          if (message != null && message!.isNotEmpty) ...[
            const Text('  ·  ', style: TextStyle(color: Colors.white70)),
            Expanded(
              child: Text(
                message!,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ] else
            const Spacer(),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              shape: const StadiumBorder(),
            ),
            onPressed: () => context.read<PanelNav>().go(PanelSection.crisis),
            child: const Text('Kriz ekranına git →', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
