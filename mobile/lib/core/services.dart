import 'package:flutter/widgets.dart';

import 'app_navigator.dart';
import 'location/location_service.dart';
import 'server/api_client.dart';
import 'server/city_mode_sync.dart';
import 'server/server_config.dart';

/// Uygulamanın paylaşılan servisleri. `main.dart` bir kez kurar, ekranlar
/// `ServicesScope.of(context)` ile ulaşır (sınıflar birbirini doğrudan kurmaz).
class AppServices {
  AppServices({
    required this.config,
    ApiClient? api,
    CityModeSync? cityModeSync,
    LocationProvider? location,
  }) : api = api ?? ApiClient(config),
       location = location ?? NoLocationProvider() {
    this.cityModeSync =
        cityModeSync ?? CityModeSync(api: this.api, onChange: (_, _) {});
  }

  /// Testler ve sunucusuz çalışma için: varsayılan adres, sabit cihaz kimliği, konum yok.
  factory AppServices.offline() =>
      AppServices(config: ServerConfig(deviceId: 'offline-device'));

  final ServerConfig config;
  final ApiClient api;

  /// Telefonun konumu (asistan en yakın toplanma alanı için, ihbar konumu için).
  final LocationProvider location;

  /// `main.dart` kriz modunu AppState'e bağlayan sürümle değiştirir.
  late CityModeSync cityModeSync;
  final AppNavigator navigator = AppNavigator();
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ServicesScope>()!.services;

  @override
  bool updateShouldNotify(ServicesScope oldWidget) =>
      services != oldWidget.services;
}
