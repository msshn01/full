import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_navigator.dart';
import '../core/location/location_service.dart';
import '../core/services.dart';
import '../features/assistant/assistant_page.dart';
import '../features/home/home_page.dart';
import '../features/emergency/emergency_page.dart';
import '../features/report/report_page.dart';
import '../widgets/motion.dart';
import 'app.dart';
import 'settings_sheet.dart';
import 'theme.dart';

/// Uygulama kabuğu: Erzincan temalı üst çubuk + yumuşak geçişli 4 sekme + özel alt navigasyon.
/// Sekmeler: Ana Sayfa (Emircan) · Asistan (Temel) · Bildir (İzzet) · Acil (Musa)
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  static const homeTab = 0;
  static const assistantTab = 1;
  static const reportTab = 2;
  static const emergencyTab = 3;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  int _index = AppShell.homeTab;
  bool? _wasCrisis;

  // Sekme geçiş animasyonu. Sayfalar (IndexedStack) hiç yeniden kurulmaz;
  // yalnızca yeni sekme hafifçe belirir. Önceden anahtar değişimi bütün sayfaları
  // silip baştan kuruyordu: ana sayfa her geçişte yeniden yükleniyor ve kasıyordu.
  late final AnimationController _tabAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final Animation<double> _tabFade = Tween<double>(
    begin: 0.6,
    end: 1,
  ).animate(CurvedAnimation(parent: _tabAnim, curve: Curves.easeOut));

  AppNavigator? _navigator;

  @override
  void initState() {
    super.initState();
    // Konum izni uygulama açılınca bir kez sorulur (asistan en yakın toplanma alanını,
    // ihbar formu konumu bunun sayesinde bilir). İlk kare çizildikten sonra sorulur ki
    // izin penceresi boş ekranın üstünde açılmasın.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final location = ServicesScope.of(context).location;
      final status = await location.requestPermission();
      if (status == LocationStatus.granted) await location.current();
    });
  }

  @override
  void dispose() {
    _navigator?.removeListener(_onNavigate);
    _tabAnim.dispose();
    super.dispose();
  }

  /// Başka bir ekrandan (ör. asistan butonu) gelen sekme isteği.
  void _onNavigate() {
    final tab = _navigator?.takeTab();
    if (tab == null || !mounted) return;
    _selectTab(switch (tab) {
      AppTab.home => AppShell.homeTab,
      AppTab.assistant => AppShell.assistantTab,
      AppTab.report => AppShell.reportTab,
      AppTab.emergency => AppShell.emergencyTab,
    });
  }

  static const _pages = <Widget>[
    HomePage(),
    AssistantPage(),
    ReportPage(),
    EmergencyPage(),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Dinleyici yalnızca bir kez eklenir (didChangeDependencies birçok kez çağrılır).
    if (_navigator == null) {
      _navigator = ServicesScope.of(context).navigator;
      _navigator!.addListener(_onNavigate);
    }
    final isCrisis = AppScope.of(context).isCrisis;
    // Kriz modu AÇILDIĞI anda Acil sekmesine geç (kullanıcı sonra başka sekmeye geçebilir).
    if (_wasCrisis == false && isCrisis) {
      _index = AppShell.emergencyTab;
    }
    _wasCrisis = isCrisis;
  }

  void _selectTab(int next) {
    if (_index == next) return;
    HapticFeedback.selectionClick();
    setState(() => _index = next);
    _tabAnim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final user = state.user;
    final initial = (user != null && user.firstName.characters.isNotEmpty)
        ? user.firstName.characters.first.toUpperCase()
        : null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 70,
        flexibleSpace: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: state.isCrisis
                  ? const [AppColors.crisisDeep, AppColors.crisis]
                  : const [AppColors.brandDeep, AppColors.brand],
            ),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.45),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  AppColors.erzincanArtwork,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: AppColors.alpineTeal,
                    child: const Icon(
                      Icons.location_city_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('CanMobil'),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (state.isCrisis) ...[
                        const PulseDot(color: Color(0xFFFFD54F), size: 6),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          state.isCrisis
                              ? 'Erzincan · KRİZ MODU'
                              : 'Erzincan Akıllı Şehir',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _HeaderActionButton(
            tooltip: 'Ayarlar ve profil',
            onTap: () => showSettingsSheet(context),
            highlighted: initial != null,
            child: initial != null
                ? Text(
                    initial,
                    style: text.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : const Icon(
                    Icons.settings_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: state.isCrisis
                ? _CrisisBanner(message: state.crisisMessage)
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: FadeTransition(
              opacity: _tabFade,
              child: IndexedStack(index: _index, children: _pages),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _CanMobilNavBar(
        selectedIndex: _index,
        isCrisis: state.isCrisis,
        onSelect: _selectTab,
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
    this.highlighted = false,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: highlighted
            ? AppColors.copper.withValues(alpha: 0.92)
            : Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      ),
    );
  }
}

class _NavItemSpec {
  const _NavItemSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.accent,
    this.isEmergency = false,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Color accent;
  final bool isEmergency;
}

/// Erzincan temalı, yüzer kapsül görünümlü, yumuşak animasyonlu alt navigasyon çubuğu.
class _CanMobilNavBar extends StatelessWidget {
  const _CanMobilNavBar({
    required this.selectedIndex,
    required this.isCrisis,
    required this.onSelect,
  });

  final int selectedIndex;
  final bool isCrisis;
  final ValueChanged<int> onSelect;

  static const _items = <_NavItemSpec>[
    _NavItemSpec(
      label: 'Ana Sayfa',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      accent: AppColors.brand,
    ),
    _NavItemSpec(
      label: 'Asistan',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
      accent: AppColors.alpineTeal,
    ),
    _NavItemSpec(
      label: 'Bildir',
      icon: Icons.campaign_outlined,
      selectedIcon: Icons.campaign_rounded,
      accent: AppColors.copper,
    ),
    _NavItemSpec(
      label: 'Acil',
      icon: Icons.sos_rounded,
      selectedIcon: Icons.sos_rounded,
      accent: AppColors.crisis,
      isEmergency: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: isCrisis
                  ? AppColors.crisis.withValues(alpha: 0.45)
                  : scheme.outlineVariant,
              width: isCrisis ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: (isCrisis ? AppColors.crisis : AppColors.brandDeep)
                    .withValues(alpha: 0.12),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavBarItem(
                    spec: _items[i],
                    selected: selectedIndex == i,
                    isCrisis: isCrisis,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.spec,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
  });

  final _NavItemSpec spec;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = isCrisis ? AppColors.crisis : spec.accent;
    final bgColor = selected
        ? (spec.isEmergency
              ? AppColors.crisis
              : activeColor.withValues(alpha: 0.13))
        : (spec.isEmergency
              ? AppColors.dangerBg.withValues(alpha: 0.65)
              : Colors.transparent);
    final iconColor = selected
        ? (spec.isEmergency ? Colors.white : activeColor)
        : (spec.isEmergency ? AppColors.crisis : const Color(0xFF53687E));
    final textColor = selected
        ? (spec.isEmergency ? Colors.white : activeColor)
        : (spec.isEmergency ? AppColors.crisis : const Color(0xFF475B70));

    return Semantics(
      selected: selected,
      button: true,
      label: spec.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedScale(
                      scale: selected ? 1.12 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        selected ? spec.selectedIcon : spec.icon,
                        color: iconColor,
                        size: 25,
                      ),
                    ),
                    if (spec.isEmergency && isCrisis)
                      const Positioned(
                        right: -8,
                        top: -5,
                        child: PulseDot(color: Color(0xFFFFD54F), size: 6),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    spec.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: textColor,
                      letterSpacing: -0.1,
                    ),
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

class _CrisisBanner extends StatelessWidget {
  const _CrisisBanner({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.crisis, Color(0xFFC62828)],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, AppSpacing.md, 12),
        child: Row(
          children: [
            const PulseDot(color: Color(0xFFFFD54F), size: 9),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message ?? 'Acil durum ilan edildi. Acil sekmesindeki talimatları izleyin.',
                style: text.bodyMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
