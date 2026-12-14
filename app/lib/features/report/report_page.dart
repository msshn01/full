import 'package:flutter/material.dart';

/// İhbar / arıza / yardım bildirimi (sahibi: İzzet).
/// Form → POST /api/reports/classify (triyaj) → POST /api/reports. "Bildirimlerim" listesi.
class ReportPage extends StatelessWidget {
  const ReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('İhbar — İzzet'));
  }
}
