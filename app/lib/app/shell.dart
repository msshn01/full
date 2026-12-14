import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_navigator.dart';
import '../core/city_mode_service.dart';
import '../features/assistant/assistant_page.dart';
import '../features/daily/daily_page.dart';
import '../features/emergency/emergency_page.dart';
import '../features/report/report_page.dart';

/// Alt menülü uygulama kabuğu (sahibi: Emircan).
/// Kriz modu açılınca otomatik olarak "Acil" sekmesine geçer (detaylar Musa ile).
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _emergencyTab = 3;
  int _index = 0;
  bool _wasCrisis = false;
  NavigationRequest? _lastNavigation;

  /// AppNavigator ekranı → alt menü sekmesi. Hedef ekran isteği kendisi `take` ile alır.
  static int _tabFor(AppScreen screen) => switch (screen) {
        AppScreen.daily => 0,
        AppScreen.assistant => 1,
        AppScreen.reportForm || AppScreen.myReports => 2,
        AppScreen.emergency || AppScreen.assemblyPoints => 3,
      };

  static const _pages = <Widget>[
    DailyPage(),
    AssistantPage(),
    ReportPage(),
    EmergencyPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final cityMode = context.watch<CityModeService>();
    if (cityMode.isCrisis && !_wasCrisis) _index = _emergencyTab;
    _wasCrisis = cityMode.isCrisis;

    // Asistan butonları vb. "şu ekrana git" istekleri
    final navigation = context.watch<AppNavigator>().pending;
    if (navigation != null && !identical(navigation, _lastNavigation)) {
      _index = _tabFor(navigation.screen);
      _lastNavigation = navigation;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(cityMode.isCrisis ? 'KRİZ MODU' : 'ŞehirAsistan'),
        actions: [
          if (cityMode.offline)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Tooltip(message: 'Sunucuya ulaşılamıyor', child: Icon(Icons.cloud_off)),
            ),
        ],
      ),
      body: Column(
        children: [
          if (cityMode.isCrisis && (cityMode.state.message ?? '').isNotEmpty)
            MaterialBanner(
              content: Text(cityMode.state.message!),
              leading: const Icon(Icons.warning_amber),
              actions: const [SizedBox.shrink()],
            ),
          Expanded(child: IndexedStack(index: _index, children: _pages)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Ana Sayfa'),
          NavigationDestination(icon: Icon(Icons.chat_outlined), selectedIcon: Icon(Icons.chat), label: 'Asistan'),
          NavigationDestination(icon: Icon(Icons.report_outlined), selectedIcon: Icon(Icons.report), label: 'Bildir'),
          NavigationDestination(icon: Icon(Icons.sos_outlined), selectedIcon: Icon(Icons.sos), label: 'Acil'),
        ],
      ),
    );
  }
}
