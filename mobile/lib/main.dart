import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/app.dart';
import 'app/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Uygulama hep dikey çalışır (demo sırasında yan dönüp bozulmasın)
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final state = AppState();
  await state.load();

  runApp(SehirAsistanApp(state: state));
}
