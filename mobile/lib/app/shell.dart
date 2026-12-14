import 'package:flutter/material.dart';

import '../features/home/home_page.dart';
import '../features/placeholders.dart';
import 'app.dart';
import 'settings_sheet.dart';
import 'theme.dart';

/// Uygulama kabuğu: üst başlık + 4 sekmeli alt menü.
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

class _AppShellState extends State<AppShell> {
  int _index = AppShell.homeTab;
  bool? _wasCrisis;

  static const _pages = <Widget>[
    HomePage(),
    AssistantPlaceholder(),
    ReportPlaceholder(),
    EmergencyPlaceholder(),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isCrisis = AppScope.of(context).isCrisis;
    // Kriz modu AÇILDIĞI anda Acil sekmesine geç (kullanıcı sonra başka sekmeye geçebilir).
    if (_wasCrisis == false && isCrisis) {
      _index = AppShell.emergencyTab;
    }
    _wasCrisis = isCrisis;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('CanMobil'),
            Text(
              state.isCrisis ? 'Erzincan · KRİZ MODU' : 'Erzincan',
              style: text.bodySmall?.copyWith(
                color: state.isCrisis ? Colors.white : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Hesabım',
            iconSize: 30,
            constraints: const BoxConstraints(minWidth: AppSpacing.minTouch, minHeight: AppSpacing.minTouch),
            icon: const Icon(Icons.account_circle_rounded),
            onPressed: () => showSettingsSheet(context),
          ),
          IconButton(
            tooltip: 'Yazı boyutu ve ayarlar',
            iconSize: 28,
            constraints: const BoxConstraints(minWidth: AppSpacing.minTouch, minHeight: AppSpacing.minTouch),
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: () => showSettingsSheet(context),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Column(
        children: [
          if (state.isCrisis) _CrisisBanner(message: state.crisisMessage),
          Expanded(child: IndexedStack(index: _index, children: _pages)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Asistan',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign_rounded),
            label: 'Bildir',
          ),
          NavigationDestination(
            // Seçili değilken kırmızı (hep dikkat çeksin); seçiliyken temanın
            // kontrast rengi kullanılır, yoksa kırmızı zemin üstünde kaybolur.
            icon: Icon(Icons.sos_rounded, color: AppColors.crisis),
            selectedIcon: Icon(Icons.sos_rounded),
            label: 'Acil',
          ),
        ],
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
        color: AppColors.crisis,
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 12),
        child: Row(
          children: [
            const Icon(Icons.warning_rounded, color: Colors.white, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message ?? 'Acil durum ilan edildi. Acil sekmesindeki talimatları izleyin.',
                style: text.bodyLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
