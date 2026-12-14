import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_app/features/panel/pages/operations_page.dart';

void main() {
  testWidgets(
      'Demo is explicit, approval goes to server, all decision tabs render',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    bool approved = false;
    final calls = <String>[];
    Future<Map<String, dynamic>> load(bool demo) async => {
          'generatedAt': '2026-12-14T12:00:00Z',
          'demo': demo,
          'notes': [],
          'transit': {
            'notes': [],
            'buses': [],
            'stops': [
              {
                'id': 'university',
                'name': 'Üniversite · demo durağı',
                'line': 'D1',
                'waiting': 45,
                'regularSeats': 12,
                'capacityGap': 33,
                'countSource': demo ? 'DEMO' : 'MANUAL',
                'observedAt': '2026-12-14T12:00:00Z',
                'busId': 'DEMO-01',
                'extraEta': 4,
                'status': approved ? 'APPROVED' : 'PROPOSED',
                'reasons': ['45 bekleyen'],
                'forecast': null,
              }
            ]
          },
          'salting': [
            {
              'name': 'Hastane yolu',
              'priority': 90,
              'condition': 'ICE',
              'lengthMeters': 200,
              'reasons': ['Buzlanma']
            }
          ],
          'assembly': {
            'areas': [],
            'transfers': [],
            'unassigned': 0,
            'notes': []
          },
          'incidents': [
            {
              'category': 'SU_KANALIZASYON',
              'recurring': true,
              'priority': 70,
              'count': 5,
              'openCount': 3,
              'distinctDays': 5,
              'recommendation': 'Kök neden araştırması',
              'reasons': [],
              'reportIds': [1, 2, 3]
            }
          ],
        };
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OperationsPage(
                showMap: false,
                loader: load,
                action: (path, body) async {
                  calls.add(path);
                  if (path.endsWith('/approve')) approved = true;
                }))));
    await tester.pumpAndSettle();
    expect(find.textContaining('MEVCUT KAYITLAR'), findsOneWidget);
    await tester.tap(find.text('Sunum senaryosunu başlat'));
    await tester.pumpAndSettle();
    expect(calls, contains('/api/panel/operations/demo/reset'));
    expect(find.textContaining('SUNUM SENARYOSU'), findsOneWidget);
    await tester.tap(find.text('Ek seferi simülasyonda onayla'));
    await tester.pumpAndSettle();
    expect(calls, contains('/api/panel/operations/transit/approve'));
    expect(find.textContaining('Vatandaş önizlemesi'), findsOneWidget);
    await tester.tap(find.text('Tuzlama öncelikleri'));
    await tester.pumpAndSettle();
    expect(find.text('1. Hastane yolu'), findsOneWidget);
    await tester.tap(find.text('Toplanma kapasitesi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Alternatif kapasite bulunamayan: 0'),
        findsOneWidget);
    await tester.tap(find.text('Tekrarlayan sorunlar'));
    await tester.pumpAndSettle();
    expect(find.text('Kök neden araştırması'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Failure is visible and retry is available', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OperationsPage(
                showMap: false,
                loader: (_) async => throw Exception('offline')))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Veriler yenilenemedi'), findsOneWidget);
    expect(find.text('Yenile'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
