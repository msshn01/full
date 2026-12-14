import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Uygulama hep dikey çalışır (demo sırasında yan dönüp bozulmasın)
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const SehirAsistanApp());
}

class SehirAsistanApp extends StatelessWidget {
  const SehirAsistanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'ŞehirAsistan',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Text('ŞehirAsistan Erzincan', style: TextStyle(fontSize: 24)),
          ),
        ),
      ),
    );
  }
}
