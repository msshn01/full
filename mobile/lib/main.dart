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
import 'features/emergency/mesh/mesh_controller.dart';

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
  // Kriz modunun iki kaynağı var: sunucu (panel) ve internetsiz acil durum ağı (LoRa kartları).
  // İkisinden biri ACİL derse kriz. Kartın NORMAL demesi tek başına krizi kapatmaz;
  // sunucu da NORMAL ise kapanır (ve sunucunun NORMAL demesi, kart ACİL'ken krizi kapatmaz).
  const meshCrisisMessage = 'İnternetsiz acil durum ağı aktif';
  var serverCrisis = false;
  final mesh = MeshController(location: services.location)
    // Kart yokken bile, internet varsa yardım çağrısı merkeze ulaşsın.
    ..serverReport = (body) async {
      try {
        await services.api.post(
          '/api/safety-checks',
          body,
          timeout: const Duration(seconds: 8),
        );
        return true;
      } catch (_) {
        return false;
      }
    };
  mesh.onAcilChanged = (acil) {
    if (acil) {
      if (!state.isCrisis) {
        state.setCityMode(CityMode.crisis, message: meshCrisisMessage);
      }
    } else if (!serverCrisis && state.crisisMessage == meshCrisisMessage) {
      state.setCityMode(CityMode.normal);
    }
  };
  services.cityModeSync = CityModeSync(
    api: services.api,
    onChange: (crisis, message) {
      serverCrisis = crisis;
      if (!crisis && mesh.networkAcil) {
        // Kriz artık yalnızca kartlardan geliyor: kart NORMAL deyince kapanabilsin diye
        // krizi kartın mesajıyla sürdür (sunucunun mesajı kalırsa kriz hiç kapanmaz).
        state.setCityMode(CityMode.crisis, message: meshCrisisMessage);
        return;
      }
      state.setCityMode(
        crisis ? CityMode.crisis : CityMode.normal,
        message: message,
      );
    },
  )..start();
  announcementSource = FallbackAnnouncementSource(
    ServerAnnouncementSource(services.api),
    const SeedAnnouncementSource(),
  );
  briefingSource = ServerBriefingSource(services.api);
  unawaited(registerDevice(services.api));

  runApp(SehirAsistanApp(state: state, services: services, mesh: mesh));
}
