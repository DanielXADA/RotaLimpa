import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/belem_boundary.dart';
import 'package:coleta_gps/screens/citizen_map_screen.dart';
import 'package:coleta_gps/screens/citizen_dashboard_screen.dart';
import 'package:coleta_gps/app/app_routes.dart';

String polygonFixture(
  List<dynamic> geometry, {
  String code = '1501402',
  String type = 'Polygon',
}) => jsonEncode({
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {'codarea': code},
      'geometry': {'type': type, 'coordinates': geometry},
    },
  ],
});
void main() {
  final original = File(BelemBoundary.assetPath).readAsStringSync();
  test(
    'malha IBGE inclui limites de área urbana, Mosqueiro, Outeiro e Cotijuba',
    () {
      final boundary = BelemBoundary.fromGeoJson(original);
      expect(boundary.areas, isNotEmpty);
      for (final p in [
        const LatLng(-1.455, -48.49),
        const LatLng(-1.16, -48.47),
        const LatLng(-1.30, -48.455),
        const LatLng(-1.26, -48.55),
      ]) {
        expect(boundary.bounds.contains(p), true);
      }
      expect(boundary.bounds.contains(const LatLng(-3, -60)), false);
      expect(boundary.areas.first.outline.length, 283);
    },
  );
  test('multipolígono preserva ilhas e buracos', () {
    final outer = [
          [0, 0],
          [2, 0],
          [2, 2],
          [0, 2],
          [0, 0],
        ],
        hole = [
          [.5, .5],
          [1, .5],
          [1, 1],
          [.5, 1],
          [.5, .5],
        ],
        island = [
          [3, 3],
          [4, 3],
          [4, 4],
          [3, 4],
          [3, 3],
        ];
    final b = BelemBoundary.fromGeoJson(
      polygonFixture([
        [outer, hole],
        [island],
      ], type: 'MultiPolygon'),
    );
    expect(b.areas.length, 2);
    expect(b.areas.first.holes.length, 1);
    expect(b.bounds.northeast, const LatLng(4, 4));
  });
  test('malha incorreta ou contorno aberto não é aceita', () {
    final ring = [
      [0, 0],
      [1, 0],
      [1, 1],
      [0, 0],
    ];
    expect(
      () => BelemBoundary.fromGeoJson(polygonFixture([ring], code: 'other')),
      throwsFormatException,
    );
    expect(
      () => BelemBoundary.fromGeoJson(
        polygonFixture([
          [
            [0, 0],
            [1, 0],
            [1, 1],
            [0, 1],
          ],
        ]),
      ),
      throwsFormatException,
    );
    expect(
      () => BelemBoundary.fromGeoJson(
        polygonFixture([
          [
            [181, 0],
            [1, 0],
            [1, 1],
            [181, 0],
          ],
        ]),
      ),
      throwsFormatException,
    );
  });
  testWidgets('mapa abre na localização do morador sem contornos', (
    tester,
  ) async {
    const location = LatLng(-1.4532, -48.4604);
    GoogleMap? captured;
    await tester.pumpWidget(
      MaterialApp(
        home: CitizenMapScreen(
          locationLoader: () async => location,
          mapBuilder: (map) {
            captured = map;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(captured!.initialCameraPosition.target, location);
    expect(captured!.initialCameraPosition.zoom, 17);
    expect(captured!.polygons, isEmpty);
    expect(captured!.myLocationEnabled, true);
    expect(captured!.minMaxZoomPreference.minZoom, 3);
    expect(find.textContaining('contorno verde'), findsNothing);
  });
  testWidgets('falha de localização abre Belém e oferece nova tentativa', (
    tester,
  ) async {
    var calls = 0;
    var maps = 0;
    GoogleMap? captured;
    await tester.pumpWidget(
      MaterialApp(
        home: CitizenMapScreen(
          locationLoader: () async {
            calls++;
            if (calls == 1) throw const FormatException('invalid');
            return const LatLng(-1.4532, -48.4604);
          },
          mapBuilder: (map) {
            maps++;
            captured = map;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tentar'), findsOneWidget);
    expect(maps, 1);
    expect(
      captured!.initialCameraPosition.target,
      const LatLng(-1.4558, -48.4902),
    );
    await tester.tap(find.text('Tentar'));
    await tester.pumpAndSettle();
    expect(maps, 2);
    expect(
      captured!.initialCameraPosition.target,
      const LatLng(-1.4532, -48.4604),
    );
  });
  testWidgets('painel do cidadão abre mapa municipal pelo botão', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const CitizenDashboardScreen(
          email: 'local@test.com',
          nome: 'Morador',
        ),
        routes: {
          AppRoutes.citizenMap: (_) => CitizenMapScreen(
            locationLoader: () async => const LatLng(-1.4532, -48.4604),
            mapBuilder: (_) => const SizedBox(),
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Perfil'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Mapa da região'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Mapa da região'));
    await tester.pumpAndSettle();
    expect(find.byType(CitizenMapScreen), findsOneWidget);
    expect(find.text('Mapa de Belém'), findsOneWidget);
  });
}
