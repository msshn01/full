import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/app_state.dart';
import 'core/location/location_service.dart';
import 'core/server/city_mode_sync.dart';
import 'core/server/server_config.dart';
import 'core/services.dart';
import 'data/announcements.dart';
import 'data/briefing.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Uygulama hep dikey çalışır (demo sırasında yan dönüp bozulmasın)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final state = AppState();
  await state.load();

  // Sunucu (Spring) bağlantısı. Sunucu kapalıysa uygulama yerel verilerle çalışır.
  final config = await ServerConfig.load();
  final services = AppServices(
    config: config,
    location: DeviceLocationProvider(),
  );
  services.cityModeSync = CityModeSync(
    api: services.api,
    onChange: (crisis, message) => state.setCityMode(
      crisis ? CityMode.crisis : CityMode.normal,
      message: message,
    ),
  )..start();
  announcementSource = FallbackAnnouncementSource(
    ServerAnnouncementSource(services.api),
    const SeedAnnouncementSource(),
  );
  briefingSource = ServerBriefingSource(services.api);
  unawaited(registerDevice(services.api));

  runApp(SehirAsistanApp(state: state, services: services));
}
