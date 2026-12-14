import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'core/app_navigator.dart';
import 'core/city_mode_service.dart';

/// Vatandaş uygulaması giriş noktası.
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CityModeService()..start()),
        ChangeNotifierProvider(create: (_) => AppNavigator()),
      ],
      child: const CitizenApp(),
    ),
  );
}
