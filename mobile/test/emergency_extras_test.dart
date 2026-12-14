import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/core/location/location_service.dart';
import 'package:sehir_asistan/features/emergency/assembly/assembly_page.dart';
import 'package:sehir_asistan/features/emergency/assembly/assembly_points.dart';
import 'package:sehir_asistan/features/emergency/guide/quake_guide_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FixedLocation implements LocationProvider {
  _FixedLocation(this.point);

  final GeoPoint? point;

  @override
  final ValueNotifier<LocationStatus> status = ValueNotifier(
    LocationStatus.granted,
  );

  @override
  Future<GeoPoint?> current({Duration timeout = Duration.zero}) async => point;

  @override
  Future<LocationStatus> requestPermission() async => status.value;

  @override
  Future<void> openSettings() async {}
}

void main() {
  group('Toplanma alanları (internetsiz yedek)', () {
    test('Sunucu yoksa gömülü liste, en yakın önce', () async {
      SharedPreferences.setMockInitialValues({});
      // Alan 4'ün hemen yanı
      final r = await loadAssemblyPoints(
        location: _FixedLocation(const GeoPoint(39.7421, 39.4851)),
      );
      expect(r.source, AssemblySource.builtIn);
      expect(r.nearest!.name, contains('Alanı 4'));
      expect(r.nearest!.distanceKm, lessThan(0.05));
      final d = r.points.map((p) => p.distanceKm!).toList();
      expect(d, orderedEquals([...d]..sort()));
      expect(
        r.nearest!.directionsUrl,
        contains('destination=39.742000,39.485000'),
      );
    });

    test(
      'Daha önce sunucudan alınan liste telefonda saklanır ve kullanılır',
      () async {
        SharedPreferences.setMockInitialValues({
          'assembly_points_saved': jsonEncode([
            {
              'name': 'Fatih Parkı',
              'neighborhood': 'Fatih',
              'lat': 39.75,
              'lng': 39.49,
              'capacity': 500,
            },
            {'name': 'bozuk kayıt'},
          ]),
        });
        final r = await loadAssemblyPoints(location: _FixedLocation(null));
        expect(r.source, AssemblySource.saved);
        expect(r.points.single.name, 'Fatih Parkı');
        expect(r.points.single.distanceKm, isNull);
      },
    );
  });

  testWidgets('Toplanma alanı ekranı: en yakın alan ve yol tarifi', (
    tester,
  ) async {
    // Uzun ekran: tüm liste kurulsun (ortadaki harita kaydırmayı yutar).
    tester.view.physicalSize = const Size(1080, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final me = const GeoPoint(39.7501, 39.4901);
    await tester.pumpWidget(
      MaterialApp(
        home: AssemblyPointsPage(
          loader: () async => AssemblyPointsResult(
            points: [
              for (final p in builtInAssemblyPoints) p.withDistanceFrom(me),
            ]..sort((a, b) => a.distanceKm!.compareTo(b.distanceKm!)),
            source: AssemblySource.builtIn,
            me: me,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('EN YAKIN TOPLANMA ALANI'), findsOneWidget);
    expect(find.text('Yol tarifi'), findsOneWidget);
    expect(find.textContaining('İnternet yok'), findsOneWidget);
  });

  testWidgets('Deprem rehberi internetsiz açılır', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: QuakeGuidePage()));
    expect(find.text('Deprem anında: ÇÖK – KAPAN – TUTUN'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Acil numaralar'), 300);
    expect(find.text('Acil numaralar'), findsOneWidget);
  });
}
