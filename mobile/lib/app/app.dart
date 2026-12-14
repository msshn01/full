import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/register_page.dart';
import 'app_state.dart';
import 'shell.dart';
import 'theme.dart';

/// Uygulamanın her yerinden AppState'e ulaşmak için: `AppScope.of(context)`.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Dinlemeden okumak için (ör. buton içinde ayar değiştirirken).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class SehirAsistanApp extends StatelessWidget {
  const SehirAsistanApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'CanMobil',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(state.cityMode),
          locale: const Locale('tr', 'TR'),
          supportedLocales: const [Locale('tr', 'TR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Telefonun yazı boyutu × uygulama içi seçim. Çok uç değerlerde
          // ekran taşmasın diye 0.9–2.0 aralığında tutulur.
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final system = mq.textScaler.scale(16) / 16;
            final factor = (system * state.textSize.scale).clamp(0.9, 2.0);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(factor)),
              child: child!,
            );
          },
          // Kriz modunda kayıt ekranı hiç gösterilmez: acil bilgiye hemen ulaşılır.
          home: state.pastRegister || state.isCrisis ? const AppShell() : const RegisterPage(),
        ),
      ),
    );
  }
}
