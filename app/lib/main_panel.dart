import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'features/panel/ui/tokens.dart';
import 'core/city_mode_service.dart';
import 'features/panel/panel_page.dart';

/// Belediye / AFAD web paneli giriş noktası (sahibi: Temel).
/// flutter run -d chrome -t lib/main_panel.dart --dart-define=API_BASE_URL=http://localhost:8080 --dart-define=ADMIN_KEY=...
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CityModeService()..start()),
      ],
      child: MaterialApp(
        title: 'Erzincan · Belediye ve AFAD Paneli',
        debugShowCheckedModeBanner: false,
        theme: PanelTheme.build(),
        home: const PanelPage(),
      ),
    ),
  );
}
