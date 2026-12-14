import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/city_mode_service.dart';
import 'shell.dart';
import 'theme.dart';

/// Vatandaş uygulaması. Kriz modunda tema otomatik kırmızıya döner.
class CitizenApp extends StatelessWidget {
  const CitizenApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isCrisis = context.watch<CityModeService>().isCrisis;
    return MaterialApp(
      title: 'ŞehirAsistan',
      debugShowCheckedModeBanner: false,
      theme: isCrisis ? AppTheme.crisisMode() : AppTheme.normal(),
      home: const AppShell(),
    );
  }
}
