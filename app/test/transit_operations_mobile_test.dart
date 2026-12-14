import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// The mobile widget has no plugin dependencies; exercise it with the panel's installed Flutter SDK.
// ignore: avoid_relative_lib_imports
import '../../mobile/lib/features/home/transit_operations.dart';

void main() {
  testWidgets(
      'Citizen sees simulation label, explicit demo mode and approved service',
      (tester) async {
    final modes = <bool>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
        SingleChildScrollView(child: TransitOperations(load: (demo) async {
      modes.add(demo);
      return {
        'stops': [
          {
            'name': 'Üniversite',
            'status': demo ? 'APPROVED' : 'NO_DATA',
            'waiting': null,
            'extraEta': 4,
            'countSource': 'DEMO'
          }
        ]
      };
    })))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akıllı ulaşım · simülasyon'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bu bölüm gerçek sefer duyurusu değildir.'),
        findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(modes, [false, true]);
    expect(
        find.textContaining('SİMÜLASYON: Ek sefer planlandı'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
