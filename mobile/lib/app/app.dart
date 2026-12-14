import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/services.dart';
import '../features/accessibility/accessibility_alerts.dart';
import '../features/auth/register_page.dart';
import '../features/emergency/mesh/mesh_controller.dart';
import '../features/emergency/mesh/mesh_scope.dart';
import 'app_state.dart';
import 'shell.dart';
import 'theme.dart';

/// Uygulamanın her yerinden AppState'e ulaşmak için: `AppScope.of(context)`.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Dinlemeden okumak için (ör. buton içinde ayar değiştirirken).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class SehirAsistanApp extends StatelessWidget {
  SehirAsistanApp({
    super.key,
    required this.state,
    AppServices? services,
    MeshController? mesh,
  }) : services = services ?? AppServices.offline(),
       mesh = mesh ?? MeshController.offline();

  final AppState state;

  /// Sunucu bağlantısı ve yönlendirme. Testlerde verilmezse sunucusuz sürüm kullanılır.
  final AppServices services;

  /// İnternetsiz acil durum ağı (LoRa kartları). Testlerde verilmezse sahte kart, kendiliğinden bağlanmaz.
  final MeshController mesh;

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: services,
      child: AppScope(
        state: state,
        child: MeshScope(
          mesh: mesh,
          child: ListenableBuilder(
            listenable: state,
            builder: (context, _) => MaterialApp(
              title: 'CanMobil',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(
                state.cityMode,
                highContrast: state.hasDisability(DisabilityKind.vision),
                largeTargets:
                    state.hasDisability(DisabilityKind.motor) ||
                    state.hasDisability(DisabilityKind.vision),
              ),
              themeAnimationDuration: const Duration(milliseconds: 350),
              themeAnimationCurve: Curves.easeOutCubic,
              locale: const Locale('tr', 'TR'),
              supportedLocales: const [Locale('tr', 'TR')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              // Telefonun yazı boyutu × uygulama içi seçim. Çok uç değerlerde
              // ekran taşmasın diye 0.9–2.0 aralığında tutulur.
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                final system = mq.textScaler.scale(16) / 16;
                var factor = system * state.textSize.scale;
                // Görme engelli: en az 1,5 kat yazı.
                if (state.hasDisability(DisabilityKind.vision) &&
                    factor < 1.5) {
                  factor = 1.5;
                }
                return MediaQuery(
                  data: mq.copyWith(
                    textScaler: TextScaler.linear(factor.clamp(0.9, 2.0)),
                  ),
                  child: AccessibilityAlerts(child: child!),
                );
              },
              // Kriz modunda kayıt ekranı hiç gösterilmez: acil bilgiye hemen ulaşılır.
              home: AnimatedSwitcher(
                duration: const Duration(milliseconds: 380),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: state.pastRegister || state.isCrisis
                    ? const AppShell(key: ValueKey('shell'))
                    : const RegisterPage(key: ValueKey('register')),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
