import 'package:flutter/material.dart';

/// LLM şehir asistanı sohbet ekranı (sahibi: Temel).
/// POST /api/assistant/chat → { reply, sources[], actions[] }
class AssistantPage extends StatelessWidget {
  const AssistantPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Şehir Asistanı — Temel'));
  }
}
